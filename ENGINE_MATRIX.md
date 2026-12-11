# Matriz de motores e navegadores

Este documento separa o que o VultoBrowser 2 **executa dentro do proprio
processo** do que ele apenas **entrega a um navegador externo**. Nenhuma linha de
codigo dos projetos de referencia foi copiada, linkada ou embutida; o unico
componente de terceiros e o Duktape (licenca MIT), usado para executar
JavaScript.

## Resumo

| Navegador de referencia | Motor | Uso no VultoBrowser 2 |
| --- | --- | --- |
| VultoBrowser 2 | Menta (proprio) | Renderizacao in-process de HTML/CSS, layout, pintura e rede |
| Firefox | Gecko | Deteccao e handoff externo; referencia conceitual |
| Chromium / ungoogled-chromium | Blink | Deteccao e handoff externo; referencia conceitual |
| Falkon | WebKit | Deteccao e handoff externo; referencia conceitual |
| Pale Moon | Goanna | Deteccao e handoff externo; referencia conceitual |
| Internet Explorer / Edge | Trident / Blink | Deteccao e handoff externo; referencia conceitual |

O VultoBrowser 2 **nao incorpora** Gecko, Blink, WebKit, Goanna ou Trident. Nao
ha IPC de renderizacao nem DLL de terceiros carregada. O JavaScript roda no
Duktape embutido, com heap/prazos limitados e sem APIs diretas de arquivos ou
processos; `fetch`/XHR sao GET sincrono e restritos a mesma origem. A execucao
pode ser desligada nas configuracoes. O Menta e o unico motor que desenha a
pagina dentro da janela; nao se trata de sandbox nem de engine web completa.

## Menta (in-process)

- `src/menta/` implementa tokenizador HTML5, construcao de arvore, cascata CSS,
  layout de blocos e linhas, cache LRU de imagens e pintura GDI/GDI+.
- HTML e CSS sao originais, com subconjunto moderno: cores, bordas,
  espacamento, tipografia, variaveis CSS/`var()`, Flexbox basico, Grid em colunas,
  listas, tabelas simples, gradientes e imagens.
- CSS, imagens e scripts externos de paginas HTTP/HTTPS sao baixados antes do
  layout, com limites por documento; respostas gzip/deflate sao descompactadas
  por um inflater proprio, sem zlib.
- JavaScript e executado pelo Duktape embutido entre a analise e o CSS, com DOM
  proprio, teto de heap de 64 MiB, 2,5 s por script e 8 s por documento. Nao ha
  modulos nem event loop/DOM event system completos. `fetch`/XHR sao sincronos,
  apenas GET e mesma origem; nao ha APIs de arquivo/processo.
- Recursos nao suportados de proposito: Flexbox/Grid completos, animacoes,
  sombras/filtros completos, fontes web, media player, canvas e plugins.
- Extracoes de sub-recursos limitadas a `link rel=stylesheet` e `img`;
  `srcset`, `picture`, SVG inline e `background-image` remoto ficam para depois.
- Limites de recurso em `src/core/limits.hpp` protegem contra paginas hostis.

## Handoff externo

O handoff existe para o usuario abrir a mesma pagina em um navegador completo
quando precisar de recursos que o Menta nao implementa (flexbox/grid, APIs
web modernas, midia, extensoes).

### Deteccao

`src/engines/external.cpp` combina duas fontes:

1. Registro `SOFTWARE\Clients\StartMenuInternet`, em `HKLM` e `HKCU`. Em
   Windows x64 o scanner consulta as visoes `KEY_WOW64_64KEY` e
   `KEY_WOW64_32KEY`; em Windows XP usa `KEY_READ` simples.
2. Caminhos conhecidos em `ProgramFiles`, `ProgramFiles(x86)`, `ProgramW6432`,
   `LOCALAPPDATA` e `%SystemRoot%\system32` para IE, Firefox, Chrome, Edge,
   Chromium, Brave, Vivaldi, Opera, Pale Moon, Falkon, SeaMonkey, Waterfox e
   LibreWolf.

A lista e deduplicada pelo executavel (ou pelo nome, quando nao ha executavel),
ordenada sem diferenciar maiusculas e limitada a 32 entradas
(`DetectExternalBrowsers`).

### Menu e contexto

| Entrada | Onde | Acao |
| --- | --- | --- |
| Abrir no navegador externo... | Arquivo (`IDM_FILE_OPEN_WITH`) | Envia a URL da aba ativa |
| Abrir link no navegador externo... | Menu de contexto sobre link | Envia o `href` do link |
| Abrir pagina no navegador externo... | Menu de contexto da pagina | Envia a URL da aba ativa |
| about:engines | Pagina interna | Lista o motor ativo e os navegadores detectados |

O submenu mostra primeiro **Navegador padrao do sistema** e depois os
navegadores detectados. Paginas `about:` nao sao enviadas para fora.

### Lancamento

- O navegador padrao usa `ShellExecuteW(..., L"open", ...)`.
- Navegadores detectados usam o comando registrado, com substituicao de
  `%1`, `%L` e `%l`; se nao houver marcador, a URL e anexada.
- A URL e sanitizada: aspas viram `%22`, CR vira `%0D`, LF vira `%0A` e
  controles restantes sao removidos.
- Nenhum codigo do navegador externo e executado dentro do processo do
  VultoBrowser; apenas o executavel local recebe o endereco.

## Windows XP SP3

- A deteccao usa apenas `RegOpenKeyExW`, `RegQueryValueExW`,
  `GetEnvironmentVariableW`, `GetWindowsDirectoryW` e `FileExists`.
- O manifesto declara subsystem 5.01 e o build de XP usa `v141_xp`.
- O scanner de imports `tools/xpcheck.py` valida o PE gerado; o build de
  desenvolvimento atual falha por causa do CRT moderno, nao por APIs do
  VultoBrowser. Veja [XP_COMPAT.md](XP_COMPAT.md).

## Referencias

- Firefox / Gecko: separacao entre documento, estilo e pintura.
- Chromium: limites de recurso e isolamento de conteudo.
- Falkon / WebKit: simplicidade de shell nativo.
- Pale Moon / Goanna: foco em compatibilidade com sistemas antigos.
- Trident / MSHTML: navegacao Win32 e integracao com o sistema.

Essas referencias guiaram decisoes de arquitetura e interface. Todo o codigo
deste repositorio e original.
