# Auditoria do VultoBrowser 2

> Este arquivo preserva achados historicos de revisoes anteriores. A secao final
> "Reauditoria Menta 2.2" registra as mudancas atuais; a suite Windows ainda
> precisa ser reexecutada apos recompilar esta revisao.

Auditoria feita sobre o codigo original deste repositorio, com foco em
correcao funcional, vazamentos de memoria/recursos e compatibilidade com
Windows XP SP3. Nenhum codigo de navegador de terceiros foi usado como base.

## Escopo e metodo

- Revisao manual de shell Win32, abas, navegacao assincrona, persistencia,
  motor Menta, rede, cache de imagens e paginas internas.
- Ferramenta estatica `tools/audit_source.py` para chamadas inseguras e
  contagem de recursos.
- Ferramenta de imports `tools/xpcheck.py` para validar o PE contra APIs
  ausentes no XP.
- Testes internos (`--self-test`) e smoke test de GUI (`--smoke-gui`).

## Correcoes aplicadas

| # | Area | Problema | Correcao |
| --- | --- | --- | --- |
| 1 | Abas | A area de conteudo podia cobrir a faixa de abas criada por `TabCtrl_InsertItem`, principalmente ao fechar a ultima aba. | `OnSize()` passou a ser chamado em `InsertTab` e `CloseTab` para recalcular a area util com `TCM_ADJUSTRECT` (`src/ui/browser_window.cpp:764`, `:816`). |
| 2 | Sessao | Indice da aba ativa podia ficar fora da lista ao restaurar ou salvar a sessao, ativando a aba errada. | `SaveSession` e `LoadSession` limitam o indice ao intervalo valido (`src/app/profile.cpp:177` a `:212`). |
| 3 | Arquivos | Falha de escrita ou flush em `WriteFileBytesAtomic` deixava o arquivo `.tmp` no perfil. | O temporario e fechado e removido em todos os caminhos de erro (`src/core/path.cpp:239`, `:247`, `:253`). |
| 4 | Navegacao | O job era registrado na lista depois de `CreateThread`; uma thread muito rapida podia terminar antes do registro e deixar ponteiro invalido. | O job entra em `jobs_` antes da criacao da thread; se `CreateThread` falhar, sai da lista (`src/ui/navigation.cpp:94`). |
| 5 | Console | O handle de `CONOUT$` obtido por `GetStdHandle` podia ser fechado indevidamente no encerramento. | Apenas o handle criado por `CreateFileW` e fechado, via flag de propriedade e destrutor estatico (`src/core/console.cpp:15` a `:23`). |
| 6 | Regressao de recursos | Nao havia teste automatico para vazamento de GDI/USER nem de nos do DOM apos ciclos de pintura. | `TestResources` compara `GetGuiResources` antes/depois e `TestStress` verifica `LiveNodeCount()==0` (`tests/tests.cpp:568`). |
| 7 | Navegadores externos | O menu de contexto de link podia enviar um endereco `about:` para fora, pois a validacao existia apenas no comando Arquivo. | A validacao foi centralizada em `OpenUrlInExternal`, cobrindo link e pagina (`src/ui/browser_window.cpp:1299`). |

| 8 | Rede | Paginas remotas carregavam apenas o HTML: CSS externo e imagens nao eram baixados, entao sites reais apareciam sem estilo e sem imagens. | `CollectSubresourceUrls` + `FetchDocumentStyles`/`FetchDocumentImages` baixam sub-recursos na thread de rede, com limites de 8 folhas/2 MB e 12 imagens/6 MB e prazos proprios (`src/menta/net/subresources.cpp`). |
| 9 | Rede | `Content-Encoding: gzip` deixava o HTML binario e a pagina virava mojibake (python.org caiu de 1907 para 13 nos). O WinInet do XP nao decodifica gzip. | Inflater proprio em `src/menta/net/inflate.cpp` (RFC 1950/1951/1952), sem zlib, integrado em `HttpGet` (`src/menta/net/http.cpp:162`). |
| 10 | CSS | A lista de seletores da regra era limitada a 32; a folha UA tem 39 seletores e `center`/`noscript` eram descartados, colapsando paginas com tabelas (Hacker News com altura 24). | Limite elevado para 64 em `src/menta/css/stylesheet.cpp:261` e teste de regressao `TestTables`. |
| 11 | Layout | Imagens remotas com dimensao intrinseca grande estouravam a largura do documento (Apple com 3008 px) e cortavam o lado direito. | Largura intrinseca limitada a largura disponivel/max-width com altura proporcional; `img` de bloco aceita margens e centralizacao (`src/menta/layout/layout.cpp:125`). |
| 12 | Smoke test | O teste de GUI verificava a pagina apos 1,8 s e falhava em sites lentos (Wikipedia). | Polling de 300 ms enquanto `tab->loading`, com teto de 20 s (`src/ui/browser_window.cpp:32` e `:654`). |
| 13 | Rede | Resposta gzip truncada no limite de bytes fazia a pagina inteira falhar. | O prefixo ja descompactado e aproveitado com `truncated=true`; fluxos invalidos continuam rejeitados (`src/menta/net/http.cpp:226`). |
| 14 | Rede | `Content-Encoding` com Brotli ou camadas empilhadas podia produzir bytes invalidos. | `ParseContentEncoding` aceita uma unica camada gzip/x-gzip/deflate e recusa o resto (`src/menta/net/inflate.cpp:306`). |
| 15 | Recursos | Icone generico do sistema. | `Vulto_ico.jpg` convertido para `res/vulto.ico` (16 a 256 px, fundo transparente) e embutido no PE; janela e taskbar usam `IDI_APP`. |
| 16 | CSS | Seletores de irmaos (`+`, `~`) podiam varrer a lista de filhos a cada casamento e congelar a interface em DOMs hostis. | Indice de irmao cacheado em `Node::sibling_index`, atualizado em mutacoes, e orcamento global de passos (`g_selector_steps`) com reinicio por consulta (`src/menta/html/dom.cpp`, `src/menta/css/selector.cpp`). |
| 17 | Rede | O limite de bytes era aplicado apenas ao corpo comprimido; uma resposta gzip pequena podia expandir muito acima do teto. | `HttpGet` aplica o mesmo limite ao corpo decodificado e os chamadores contabilizam `response.body.size()` (`src/menta/net/http.cpp`, `src/menta/net/subresources.cpp`). |
| 18 | Rede | Redirecionamento HTTPS para HTTP era decidido, mas o aviso nao chegava a interface nem aos downloads. | `HttpResult`/`LoadedResource`/`DocumentFetch`/`DownloadResult` carregam `warn`/`warning`; a confirmacao de download e a barra de status exibem o motivo. |
| 19 | Rede | O prazo total da requisicao nao existia e um servidor lento podia prender a thread de rede indefinidamente. | `request_timeout_ms` (45 s) verificado a cada redirecionamento e leitura; com cancelamento ativo o recebimento e limitado a 4 s para notar o cancelamento; slots de download contam apenas jobs nao concluidos (`src/menta/net/http.cpp`, `src/ui/navigation.cpp`). |
| 20 | JavaScript | `localStorage` e `sessionStorage` compartilhavam o mesmo mapa e nao aplicavam quota. | Mapas separados no runtime Duktape e `QuotaExceededError` ao inserir chave nova acima de 100 itens (`src/menta/js/script.cpp`). |
| 21 | Rede | O trailer gzip (CRC32/ISIZE) nao era validado. | `GzipDecompress` compara CRC32 da saida e ISIZE com os ultimos 8 bytes; trailers truncados ou divergentes sao rejeitados (`src/menta/net/inflate.cpp`). |
| 22 | Imagens | Uma unica imagem decodificada podia ultrapassar o teto de 48 MiB e `Evict()` parava cedo. | Orcamento configuravel `max_image_cache_bytes`; imagens acima do orcamento sao recusadas e a expulsao continua ate `bytes_` caber (`src/menta/paint/image.cpp`, `src/core/limits.hpp`). |
| 23 | Documentacao | README, AUDIT e HTML5_CSS_STATUS divergiam sobre `<picture>`/`srcset` e os numeros de teste/imports eram editados a mao. | Semantica parcial documentada e testada; `tools/buildinfo.py` grava hash das fontes, hash do executavel, compilador, opcoes, data e resumos em `build/build-info.txt` a cada build. |
| 24 | JavaScript | A auditoria inicial encontrou execucao sem prazo/heap e APIs nativas capazes de ler/escrever arquivos e iniciar processos. | Em 2.2, as APIs `vulto.readFile`, `vulto.writeFile` e `vulto.exec` deixaram de ser registradas; heap Duktape limitado a 64 MiB, watchdog de 2,5 s por script e 8 s acumulados por documento. `fetch`/XHR sao GET sincrono, restringidos a mesma origem e com bloqueio de redirecionamentos cruzados; a opcao de desligar JS foi preservada. |

## Revisoes manuais sem alteracao

- `ShellExecuteW` em `src/engines/external.cpp:209` e `:291`: recebe apenas
  executavel e URL sanitizados e nao passa por `cmd.exe`. Mantido.
- `new Impl()` em `src/menta/Menta.cpp:84`: alocacao unica por motor; falha de
  memoria encerra o processo de forma explicita, sem vazamento silencioso.
  Mantido.
- **Achado historico, corrigido em 2.2:** a antiga implementacao registrava
  `vulto.exec`/`CreateProcessW` na API de scripts. As funcoes de leitura/escrita
  de arquivos e lancamento de processos foram removidas do objeto `vulto`; este
  ponto nao descreve a versao 2.2.
- `job.release()` em `src/ui/navigation.cpp:53`: intencional no encerramento
  com thread ainda ativa; o job e liberado pela propria thread. Mantido e
  documentado em ARCHITECTURE.md.
- Faixa de abas aparentemente plana em capturas: e o controle nativo
  `SysTabControl32` com o tema do sistema, nao um erro de layout.

## Evidencia de verificacao

Build de desenvolvimento (`Build_Vulto2.bat`, execucao completa em seis passos):

```text
[4/6] Testes internos
Resumo: 384 aprovados, 0 falhas
[5/6] Verificacao de imports XP
[6/6] Proveniencia do build
Proveniencia: C:\VultoBrowser 2\build\build-info.txt
[OK] C:\VultoBrowser 2\build\VultoBrowser.exe
```

Os numeros acima sao a ultima execucao registrada neste repositorio. A fonte
autoritativa e gerada a cada build:

- `build/test-report.txt` — relatorio completo dos testes internos;
- `build/xp-imports.txt` — imports do PE;
- `build/build-info.txt` — data UTC, versao do `cl.exe`, toolset, opcoes,
  quantidade e SHA-256 das fontes, SHA-256 do executavel e resumos de testes e
  imports. O relatorio de testes contem tempos de estresse que variam entre
  execucoes; os hashes identificam qual binario e qual arvore de fontes foram
  validados.

Trechos relevantes dos testes:

```text
[OK] objetos GDI liberados (antes=12 depois=12)
[OK] objetos USER liberados (antes=4 depois=4)
[OK] nenhum no vivo apos estresse (esperado=0 obtido=0)
[OK] ciclos de carga/descarte sem vazamento (vivos=0)
```

Smoke test de GUI (site real):

```text
[smoke-gui] OK: url=https://www.python.org/ titulo=Welcome to Python.org altura=5998 largura_doc=982 caixas=1062 nos=1907 viewport=999x572 abas=1
[smoke-gui] OK: url=https://news.ycombinator.com/ titulo=Hacker News altura=1988 largura_doc=982 caixas=1343 nos=1305 viewport=999x572 abas=1
```

Auditoria estatica:

```text
Arquivos: 83
[OK] Nenhuma funcao de string insegura ou chamada de sistema.
[REVISAO] 4 ponto(s) para inspecao manual
```

Os quatro pontos de revisao sao os tres itens acima mais uma segunda chamada de
`ShellExecuteW` equivalente.

Imports para XP (ultima execucao de `tools/xpcheck.py`):

```text
Formato: PE32, maquina 0x14C, subsistema 5.01
DLLs importadas: 14
Funcoes importadas: 361
[FALHA] 7 import(s) incompativel(is) com o XP
```

Os sete imports bloqueados (`GetLogicalProcessorInformation`, `FlsAlloc`,
`FlsGetValue`, `FlsSetValue`, `FlsFree`, `InitializeCriticalSectionEx`,
`GetSystemTimePreciseAsFileTime`) vem da UCRT, `vcruntime` e `concrt`
estaticas do MSVC 14.x, nao de chamadas do VultoBrowser. Todas as DLLs de
aplicacao importadas existem no XP SP3. O `v141_xp` esta instalado, mas
continua linkando a UCRT oficial 10.0.10240.0, que importa APIs de Vista+; por
isso o binario ainda nao carrega no XP. O `Build_Vulto2.bat` executa essa
verificacao em todo build e trata a falha como aviso. Veja
[XP_COMPAT.md](XP_COMPAT.md).

## Riscos residuais

- O toolset `v141_xp` esta instalado e ativo, mas a UCRT oficial por ele
  linkada importa APIs de Vista+; o `Build_Vulto2.bat` trata a checagem como
  aviso e o binario nao carrega no XP. Uma UCRT corrigida (nao suportada) ou
  uma toolchain legada seriam necessarias.
- A validacao em uma VM com Windows XP SP3 so e possivel depois de gerar um
  binario livre desses imports, incluindo GDI+, WinInet e comctl32.
- O Menta nao e um sandbox completo nem um motor moderno de compatibilidade ampla.
  Em 2.2, scripts nao recebem APIs diretas de arquivo/processo; heap e bytecode
  tem limites e `fetch`/XHR sao GET sincrono e same-origin, sem CORS completo.
  A execucao ainda ocorre no processo/thread da UI e a compilacao de um script
  (teto total de 2 MiB por documento) nao pode ser interrompida internamente.
  JavaScript deve continuar desativado para conteudo nao confiavel quando nao
  for necessario. A opcao nas configuracoes desliga a execucao por completo.
- O Menta implementa apenas um subconjunto de Flexbox/Grid e depende das fontes
  instaladas no sistema. CSS responsivo, eventos reais, timers e modulos ES nao
  sao suportados como em navegadores completos.
- O prazo total de rede e verificado entre leituras. Respostas com tamanho
  conhecido ou `Transfer-Encoding: chunked` obedecem ao prazo; uma resposta
  delimitada apenas pelo fechamento da conexao que envie bytes muito devagar
  ainda pode prender a thread ate o servidor encerrar. Cancelamento explicito e
  detectado em ate 4 s quando a leitura nao bloqueia por mais tempo que isso.
- A decodificacao GDI+ acontece antes da checagem do orcamento de cache; uma
  imagem comprimida proxima do limite de pixels pode alocar o bitmap completo
  antes de ser recusada. O orcamento impede que ela permaneca em cache.
- A extracao de sub-recursos cobre `link rel=stylesheet`, `img` e o primeiro
  candidato de `srcset`, inclusive dentro de `<picture>`. `media`, `type`,
  `sizes` e descritores `w`/`x` nao sao avaliados; SVG inline e
  `background-image` remoto nao sao processados.
- Navegadores externos sao entregues por `ShellExecuteW`; nao ha isolamento de
  processo nem sandbox para eles, pois sao aplicativos independentes.


## Reauditoria Menta 2.2 (mudancas no pacote atual)

- JavaScript: removidas as capacidades de filesystem/processo da API `vulto`;
  adicionado limite de 64 MiB, timeout cooperativo por script (2,5 s) e total
  por documento (8 s), contagem/bytes de scripts limitados; `fetch` e XHR agora
  recusam origens cruzadas e redirects para outra origem, e XHR recusa metodos
  diferentes de GET. A revisao adicional tambem separa a URL real do documento
  da base de resolucao para impedir bypass via `<base href>` e manter `location`
  correto.
- CSS: adicionadas propriedades personalizadas com heranca e resolucao `var()`
  incluindo fallback, Flexbox com direcao, distribuicao, crescimento e gaps, e
  Grid basico com colunas `fr`/fixas/`repeat()` e `minmax()` aproximado.
- Layout: corrigida medicao transversal do Flexbox para nao contabilizar padding
  e bordas duas vezes; adicionado teste de geometria para gaps e distribuicao de
  colunas.
- Regressao: testes novos cobrem APIs bloqueadas, loop infinito, heap excedido,
  origem cruzada, redirects, metodos XHR, variaveis CSS e layout Flex/Grid.
- Limite de verificacao: o pacote foi editado num ambiente Linux sem toolchain
  MSVC/Windows SDK; a suite de testes Windows ainda precisa ser compilada e
  executada no Windows. O relatorio gerado por auditoria estatica nao substitui
  essa validacao e nao certifica o navegador contra todos os ataques.
