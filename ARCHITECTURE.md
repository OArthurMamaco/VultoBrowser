# Arquitetura do VultoBrowser 2

## Visao geral

```
+--------------------------------------------------------------+
| UI (thread principal)                                        |
|  BrowserWindow  -> abas, barra de endereco, menus, status    |
|  ContentView    -> buffer duplo, rolagem, hit test, cursor   |
|  Dialogs        -> historico, favoritos, abrir arquivo       |
+-----------------------------+--------------------------------+
                              | MentaEngine (um por aba)
+-----------------------------v--------------------------------+
| Menta                                                        |
|  tokenizer -> tree builder -> DOM -> StyleEngine -> Layout   |
|  Painter (GDI) + ImageStore (GDI+) + Fonts (cache)           |
+-----------------------------+--------------------------------+
                              | FetchDocument (thread de rede)
+-----------------------------v--------------------------------+
| WinInet / arquivo local / about:                             |
+--------------------------------------------------------------+
```

Camadas:

| Pasta | Responsabilidade |
| --- | --- |
| `src/core` | texto UTF-8/UTF-16, caminhos, arquivos atomicos, RAII Win32, console, log |
| `src/menta` | motor independente da interface: HTML, CSS, JavaScript, layout, pintura, rede |
| `src/app` | perfil do usuario: settings, historico, favoritos e sessao |
| `src/engines` | deteccao e lancamento de navegadores externos |
| `src/ui` | shell Win32, abas, barra de endereco, dialogos e paginas internas |
| `tests` | testes internos do motor, da integracao e dos recursos |

## Fluxo de navegacao

1. A UI resolve o texto digitado (`ResolveTypedInput`) e consulta
   `EvaluateNavigation`, que decide se o destino e permitido, se ha aviso de
   rebaixamento HTTPS e se o destino e `about:`.
2. `about:` e resolvido no processo por `BuildInternalPage`, sem rede.
3. Para HTTP/HTTPS/arquivo, `Navigator::Start` cria um `Job` e uma thread. A
   thread chama `FetchDocument`, que aplica timeouts, limite de 8 MB, politica
   de redirecionamento e decodificacao de charset.
4. Ainda na thread de rede, `CollectSubresourceUrls` percorre o HTML e
   `FetchDocumentStyles`/`FetchDocumentImages`/`FetchDocumentScripts` baixam
   CSS, imagens e scripts externos com limites proprios (8 folhas/2 MB,
   12 imagens/6 MB, 8 scripts/2 MB, prazos de 6 s a 7 s).
5. Se a resposta usar `Content-Encoding: gzip` ou `deflate`, `HttpGet` chama o
   inflater proprio (`src/menta/net/inflate.cpp`); o WinInet do XP nao faz isso.
6. Ao terminar, a thread grava o resultado no `Job` e envia
   `WM_APP + 42` para a janela. `DrainNavigation` consome os jobs prontos e
   chama `ApplyOutcome`.
7. `ApplyOutcome` descarta resultados de navegacoes antigas comparando
   `tab->load_serial`, adota o documento no `MentaEngine` da aba, injeta CSS e
   imagens remotos, atualiza titulo/historico e troca o documento exibido no
   `ContentView`.

Enquanto uma aba carrega, outra pode carregar em paralelo. Cada aba tem no
maximo um resultado valido por vez; jobs cancelados continuam na lista ate a
thread terminar e sao descartados na chegada.

## JavaScript

`MentaEngine::AdoptFetchedDocument` executa os scripts na thread da UI, depois
da analise HTML e antes da cascata CSS, na ordem do documento. Cada documento
recebe um heap Duktape novo (`src/menta/js/script.cpp`), um conjunto de
prototipos de DOM guardados no heap stash e as APIs abaixo:

- `document`, `window`, `navigator`, `screen`, `console`, `localStorage` e
  `sessionStorage` em memoria, como antes.
- O objeto `Duktape` permanece no global; `require` e `javascript:` continuam
  fora do DOM.
- `fetch(url)` e `XMLHttpRequest` fazem GET sincrono via `HttpGet`. Sem CORS,
  a implementacao restringe requisicoes a origem real do documento e bloqueia
  redirects para outra origem; um `<base href>` so altera a resolucao de caminhos,
  nunca a origem de seguranca ou `location.href`; metodos de escrita do XHR nao
  sao suportados.
- As APIs `vulto.readFile`, `vulto.writeFile` e `vulto.exec` nao sao registradas.
  O objeto `vulto` expoe apenas sua versao; `Duktape` permanece como global de
  compatibilidade.
- O alocador aplica teto de 64 MiB ao heap. O gancho `vulto_js_deadline_ok`
  interrompe bytecode apos 2,5 s por script e limita o tempo acumulado do
  documento a 8 s. Codigo fonte tem teto total de 2 MiB e 32 scripts; compilacao
  nao pode ser interrompida pelo watchdog durante a propria chamada do parser.
- `MentaEngine::SetJavaScriptEnabled(false)` e aplicado antes de cada carga e
  pula `RunDocumentScripts` por completo.
- Nos removidos por script ficam vivos no `Runtime` enquanto wrappers JS
  puderem referencia-los.
- O heap e destruido ao fim do documento; nada persiste entre navegacoes.

## Threads e propriedade

- **Thread da UI**: unica dona de janelas, GDI, fontes, cache de imagens,
  `MentaEngine` e `Profile`. Nenhuma chamada do motor sai da UI.
- **Threads de rede**: ate 6 jobs simultaneos. Elas nao tocam em GDI nem em
  objetos da UI; apenas preenchem o `Job` e postam uma mensagem.
- **Encerramento**: `BrowserWindow::OnDestroy` cancela todos os jobs e espera
  ate 3 s. Se uma thread travar em uma chamada de rede, o `Job` e liberado
  intencionalmente para o processo, evitando use-after-free no desligamento.
- **Abas**: `BrowserWindow` possui `vector<unique_ptr<BrowserTab>>`. Cada
  `BrowserTab` possui seu `MentaEngine`, historico local, scroll e estado.
  `ContentView` apenas referencia a aba ativa; ao fechar a aba ativa, a
  referencia e zerada antes da destruicao.

## Rede e compactacao

- `HttpGet` usa `InternetOpenUrlW` e faz redirecionamentos manualmente para
  aplicar `EvaluateRedirect` a cada salto.
- O corpo e lido em blocos de 16 KB ate o limite de bytes; o excesso marca
  `truncated` em vez de falhar.
- `ParseContentEncoding` aceita apenas uma camada `gzip`/`x-gzip` ou
  `deflate`; `br` e codificacoes empilhadas geram erro explicito.
- `GzipDecompress` valida o cabecalho/infla o membro DEFLATE; `DeflateDecompress`
  detecta zlib (RFC 1950) e cai para DEFLATE bruto quando nao ha cabecalho
  valido. Ambos limitam a saida a 3x o limite de entrada (teto de 24 MB).
- Se o corpo bruto foi truncado no limite e o fluxo termina no meio, o prefixo
  ja descompactado e aproveitado com `truncated=true`; fluxos realmente
  invalidos continuam sendo rejeitados.
- Nao ha dependencia de zlib ou de APIs de Vista+; `INTERNET_OPTION_HTTP_DECODING`
  nao e usado.

## Layout e pintura

- O `ContentView` e filho do `SysTabControl32`. `TCM_ADJUSTRECT` reserva a
  faixa de abas; `InsertTab` e `CloseTab` chamam `OnSize()` para recalcular a
  area quando a primeira aba aparece ou a ultima some.
- A pintura usa buffer duplo (`CreateCompatibleDC` + bitmap) do tamanho do
  cliente. O bitmap e recriado apenas quando o tamanho muda.
- `UpdateLayout` faz ate tres passagens para decidir barras de rolagem
  vertical/horizontal e o viewport final do motor.
- Menta mede textos com DC de medicao proprio e cache de fontes por
  familia/tamanho/peso/italico. Pincéis e canetas sao cacheados por cor e
  liberados no destrutor ou em rotinas de poda.
- Imagens locais sao decodificadas por GDI+, com cache LRU de 64 entradas e
  orcamento de 48 MB de pixels decodificados.
- Imagens remotas chegam como bytes em memoria (ate 32 MB por documento) e sao
  decodificadas de `IStream` via `SHCreateMemStream`; o mesmo cache LRU guarda
  o `IStream` enquanto a imagem GDI+ existir. `Clear()` libera imagens,
  streams e os bytes remotos ao trocar de documento.
- A largura intrinseca de uma imagem sem `width` CSS e limitada a largura
  disponivel/max-width, preservando a proporcao; `img` em nivel de bloco aceita
  margens e centralizacao automatica.

## Persistencia

`Profile` grava TSV UTF-8 em `%APPDATA%\VultoBrowser2`:

- `settings.txt`: geometria da janela, estado maximizado e URL inicial.
- `history.txt`: uma entrada `url<TAB>titulo` por linha.
- `bookmarks.txt`: uma entrada `url<TAB>titulo` por linha.
- `session.txt`: `active=N` seguido das URLs, limitado a 32 abas.

Toda escrita usa arquivo temporario + `FlushFileBuffers` +
`MoveFileExW(MOVEFILE_REPLACE_EXISTING)`. Em falha, o temporario e removido.
A sessao mapeia o indice ativo depois de filtrar abas sem URL.

## Paginas internas

`BuildInternalPage` gera HTML completo com CSS moderno suportado pelo Menta
(cores, bordas, espacamento, listas, chips, tipografia, var(), Flexbox basico e
Grid em colunas; sem animacoes ou sombras completas). Sao paginas originais:

- `about:home`: atalhos e introducao.
- `about:about`: motor, limites e privacidade.
- `about:engines`: motor ativo, navegadores detectados e referencias.
- `about:blank`, pagina desconhecida e pagina de erro.

Textos dinamicos passam por `EscapeHtmlText`/`EscapeHtmlAttribute`.

## Integracao externa

`DetectExternalBrowsers` le `SOFTWARE\Clients\StartMenuInternet` em HKLM/HKCU
(nas visoes 64/32 quando o sistema e x64) e caminhos conhecidos. Cada entrada
guarda nome, executavel e template de comando. `ComposeBrowserCommand`
substitui `%1`, `%L` ou `%l` por uma URL entre aspas, com `"`, CR e LF
neutralizados; sem marcador, a URL e anexada ao final. A chamada final usa
`ShellExecuteW`, checando retorno <= 32.

A UI oferece a acao no menu Arquivo e nos menus de contexto. `about:engines`
lista o que foi detectado. Nada e incorporado ao processo do VultoBrowser.

## Testes

`--self-test` cobre URL, entidades, HTML/DOM, CSS, codificacao, politica de
seguranca, JavaScript inline e externo (execucao, DOM, erros, fetch/XHR,
arquivos, processos e a opcao de desligar), imagens, limites, gzip/deflate,
tabelas, fachada do motor,
integracao externa, paginas internas, recursos GDI/USER e estresse de
carga/descarte.
`--smoke-gui` valida a montagem real da janela e espera a navegacao terminar
(polling de 300 ms, ate 20 s). `tools/audit_source.py` faz a varredura estatica,
`tools/xpcheck.py` valida os imports do PE para XP e `tools/buildinfo.py` grava
em `build/build-info.txt` a data, o compilador, as opcoes, o SHA-256 das fontes
e do executavel e os resumos dos relatorios.
