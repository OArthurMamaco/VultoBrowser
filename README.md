# VultoBrowser 2

Navegador nativo para Windows, escrito do zero em C++17 e Win32, com motor de
renderizacao proprio (Menta). Executa JavaScript no Duktape embutido e usa o motor Menta para renderizar
HTML/CSS. A execucao pode ser desligada nas configuracoes; scripts nao recebem
APIs diretas para acessar arquivos locais ou iniciar processos. O motor ainda
nao e um sandbox completo nem substitui Blink/Gecko/WebKit; nao envia telemetria
e nao incorpora codigo de outros navegadores.

## Recursos

- Interface Win32 no estilo Internet Explorer: barra de ferramentas com icones
  proprios, barra de links, abas, barra de endereco/pesquisa, barra de status
  com progresso em quatro partes e menus em portugues.
- Modulo de clima nativo: dados atuais via Open-Meteo, cache local e cena GDI+
  animada com ceu, sol/lua, nuvens, chuva, colinas e cinco cataventos em
  profundidade, no espirito dos papeis de parede do Galaxy S II/S III.
- Motor Menta: parser HTML5 limitado, arvore DOM, cascata CSS com especificidade,
  `!important`, propriedades personalizadas e `var()`, Flexbox horizontal/vertical
  basico, Grid em colunas, gradientes lineares, cantos arredondados, cache LRU de
  imagens e pintura GDI/GDI+ com buffer duplo. `<picture>`/`srcset` usam fallback
  deterministico e nao avaliam `media`/`type`/`sizes` nem descritores `w`/`x`.
- Paginas remotas carregam CSS externo, imagens e scripts na thread de rede,
  antes da montagem do layout; os bytes remotos ficam em cache temporario por
  documento.
- JavaScript pelo Duktape embutido, com DOM proprio (consulta, atributos,
  classes, estilo inline, criacao/remocao de nos e `innerHTML`), `console`,
  `localStorage` e `sessionStorage` em memoria. Heap limitado a 64 MiB, prazo de
  2,5 s por script e 8 s por documento. `fetch`/`XMLHttpRequest` sao sincronos,
  aceitam apenas GET e bloqueiam origens cruzadas porque o motor nao implementa
  CORS; `<base href>` nao consegue trocar a origem de seguranca. Nao existem
  modulos ES, event loop ou eventos de DOM completos.
- Aba **JavaScript** nas configuracoes: a execucao fica ligada por padrao e
  pode ser desligada; a escolha e gravada no perfil e vale para as proximas
  cargas.
- Pesquisador padrao configuravel: presets (DuckDuckGo, Google, Bing, Brave,
  Wikipedia, YouTube) ou qualquer URL com `%s`/`{query}`. Modelos antigos com
  apenas o dominio sao corrigidos para o caminho de pesquisa do provedor.
- Filtro local de dominios e presets de DNS familiar: bloqueia anuncios,
  conteudo adulto e dominios enganosos conhecidos antes da requisicao, sem
  listas baixadas da internet.
- Protecao contra downloads nao autorizados: executaveis e instaladores nunca
  sao abertos automaticamente; o usuario confirma cada download e o arquivo e
  salvo sem execucao.
- Aba VPN nas configuracoes usando as conexoes RAS do Windows; a senha fica
  apenas em memoria e e zerada com `SecureZeroMemory` ao fechar.
- Descompactacao gzip/deflate implementada no proprio motor (RFC 1950/1951/1952),
  necessaria porque o WinInet do XP nao decodifica `Content-Encoding`.
- Rede WinInet com redirecionamentos manuais, timeouts, cancelamento e limite de
  tamanho; apenas HTTP/HTTPS e arquivos locais.
- Abas com historico independente, sessoes restauradas, favoritos e historico em
  arquivos TSV UTF-8 no perfil do usuario.
- Paginas internas originais em HTML5/CSS moderno: `about:home`, `about:about`,
  `about:engines`, `about:blank`, pagina de erro e pagina desconhecida.
- Deteccao de navegadores instalados e envio da pagina atual para eles sem
  embutir codigo de terceiros (menu Arquivo e menu de contexto).
- Limites de recurso para conteudo nao confiavel (documento, nos, CSS, caixas,
  imagens, historico).

## Como compilar

Requisitos: Visual Studio com carga de trabalho **Desktop development with C++**
(x86) e Windows SDK.

```bat
Build_Vulto2.bat
```

Gera `build\VultoBrowser.exe` em um unico passo: compila recursos e codigo,
roda os testes internos, verifica os imports do PE com `tools\xpcheck.py` e
grava a proveniencia em `build\build-info.txt` (data, compilador, opcoes,
SHA-256 das fontes e do executavel, resumos de testes e imports) com
`tools\buildinfo.py`. O script usa o toolset **v141_xp** (VC 14.16, SDK 7.1A)
quando o componente XP esta instalado e cai no toolset atual caso contrario.

**Limite conhecido:** mesmo o v141_xp linka a UCRT oficial, que importa APIs de
Vista+ (`FlsAlloc`, `InitializeCriticalSectionEx`, ...). O executavel sai como
PE32/subsistema 5.01, mas **nao carrega no Windows XP SP3**; o script informa
isso como aviso e conclui com sucesso. Evidencias e alternativas em
[XP_COMPAT.md](XP_COMPAT.md).

## Como executar e testar

```bat
build\VultoBrowser.exe
build\VultoBrowser.exe --url about:engines
build\VultoBrowser.exe --smoke-gui --url about:home
build\VultoBrowser.exe --self-test --report build\test-report.txt
run_tests.bat
```

`--smoke-gui` abre a janela, espera a renderizacao, valida documento, titulo,
altura, largura, caixas, nos, viewport e numero de abas, e encerra com codigo
0 (OK) ou 2 (falha). O modo nao grava no perfil.

## Integracao com navegadores externos

O VultoBrowser renderiza com o Menta no proprio processo. Para os navegadores
instalados no sistema, ele oferece **handoff**: a pagina atual (ou o link
clicado) e entregue ao executavel escolhido.

- Deteccao via `SOFTWARE\Clients\StartMenuInternet` (HKLM/HKCU, visoes WOW64)
  e caminhos conhecidos de IE, Firefox, Chrome, Edge, Chromium, Brave, Vivaldi,
  Opera, Pale Moon, Falkon, SeaMonkey, Waterfox e LibreWolf.
- Menu **Arquivo > Abrir no navegador externo...**, submenu com o navegador
  padrao do Windows e os navegadores detectados.
- Menu de contexto: **Abrir link no navegador externo...** e
  **Abrir pagina no navegador externo...**.
- Nenhuma DLL, extensao ou codigo de outro navegador e carregado; apenas o
  comando local do navegador recebe o endereco, com aspas e quebras de linha
  neutralizadas. O unico componente de terceiros e o Duktape (licenca MIT),
  compilado estaticamente para executar JavaScript.

Detalhes e matriz de motores em [ENGINE_MATRIX.md](ENGINE_MATRIX.md).

## Limites ativos

| Recurso | Limite |
| --- | --- |
| Documento baixado/decodificado | 8 MB |
| Nos no DOM | 200.000 |
| Profundidade do DOM | 256 |
| CSS | 2 MB e 20.000 regras |
| Caixas de layout | 300.000 |
| Imagem | 24 MB (2 MB por imagem remota) |
| CSS remoto | 8 folhas, 512 KB cada, 2 MB no total |
| Imagens remotas | 12 por pagina, 6 MB no total |
| Historico | 2.000 entradas |
| Favoritos | 500 entradas |
| Redirecionamentos de pagina | 10 |
| Codigo JavaScript por documento | 2 MiB, no maximo 32 scripts |
| Heap JavaScript por documento | 64 MiB |
| Execucao JavaScript | 2,5 s por script; 8 s acumulados por documento |
| Resposta de `fetch`/`XMLHttpRequest` | 8 MiB, GET sincrono e mesma origem |

Os limites ficam em `src/core/limits.hpp` e sao aplicados pelo parser, pelo
layout, pela rede e pelo alocador do Duktape. O watchdog de JavaScript interrompe
execucao de bytecode; a compilacao do codigo continua limitada pelo teto de
bytes. Requisicoes de rede sao limitadas por tamanho e timeout, mas sao sincrona
na thread que executa os scripts.

## Estrutura

```
src/core/       utilitarios: texto, caminhos, arquivos, janela, console, log
src/menta/      motor: HTML, CSS, layout, pintura, imagens, rede, seguranca
src/engines/    deteccao e lancamento de navegadores externos
src/app/        perfil: configuracoes, historico, favoritos e sessao
src/ui/         shell Win32, abas, barra de endereco, dialogos, paginas internas
res/            menu, aceleradores, dialogos, manifesto e icone
tests/          testes internos e paginas de fixture
tools/          xpcheck.py, buildinfo.py e audit_source.py
```

Arquitetura e fluxo de dados: [ARCHITECTURE.md](ARCHITECTURE.md).
Auditoria e correcoes: [AUDIT.md](AUDIT.md).

## Limitacoes de renderizacao

- JavaScript usa Duktape com ES5.1 e suporte parcial a recursos posteriores; nao
  ha modulos, `canvas`, event loop completo, timers funcionais nem eventos reais
  do DOM. O armazenamento e em memoria. `fetch`/`XMLHttpRequest` sao GET sincrono
  e restritos a mesma origem. O watchdog limita bytecode, mas a rede sincrona
  pode bloquear a UI ate o timeout da requisicao.
- Flexbox e Grid sao implementacoes parciais: nao ha `flex-wrap`/`flex-shrink`
  completos, linhas explicitas de Grid, areas ou sizing intrinseco. Fontes web
  tambem nao estao implementadas.
- Sem animacoes, sombras e filtros completos; TLS/SNI dependem do WinInet da
  versao do Windows em uso.
- A extracao de sub-recursos cobre `<link rel="stylesheet">`, `<img>` e o
  primeiro candidato de `srcset`, inclusive dentro de `<picture>`. A escolha e
  um fallback: `media`, `type`, `sizes` e descritores `w`/`x` nao sao avaliados,
  entao sites responsivos podem receber uma variante que nao e a ideal. SVG
  inline e `background-image` remoto nao sao processados.

## Privacidade e seguranca

- JavaScript nao e um sandbox de navegador completo, mas nao expoe APIs diretas
  de filesystem ou processos. Heap e execucao tem limites; `fetch`/`XMLHttpRequest`
  sao GET sincrono e restritos a origem real do documento (redirecionamentos
  cruzados tambem sao recusados); `<base href>` nao altera essa origem. Como o
  motor proprio ainda nao implementa todas as politicas e
  APIs de Chromium, mantenha JavaScript desativado em paginas que nao exigem.
  `javascript:` continua recusado na navegacao.
- O filtro de dominios e os presets de DNS bloqueiam anuncios, conteudo adulto
  e dominios enganosos conhecidos antes da conexao.
- Downloads de executaveis e instaladores exigem confirmacao e nunca sao
  abertos automaticamente pelo navegador.
- Paginas remotas nao podem ler arquivos locais nem CSS local.
- Redirecionamentos e navegacao passam por politica propria; rebaixamento de
  HTTPS para HTTP gera aviso.
- Perfil, historico, favoritos e sessao ficam apenas em arquivos locais em
  `%APPDATA%\VultoBrowser2`; escritas sao atomicas.
- Downloads nao sao iniciados automaticamente; tipos nao renderizaveis geram
  erro explicito.


## Atualizacao Menta 2.2

Veja [HTML5_CSS_STATUS.md](HTML5_CSS_STATUS.md) para as melhorias de parsing HTML/CSS e os limites de compatibilidade desta revisao. Recompile com `Build_Vulto2.bat` e execute `run_tests.bat` para validar o codigo atualizado.
