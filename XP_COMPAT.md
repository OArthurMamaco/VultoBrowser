# Compatibilidade com Windows XP SP3

## Alvo do projeto

- Binario **x86 de 32 bits**, Unicode, subsistema **5.01** (Windows XP).
- Runtime C/C++ **estatico** (`/MT`), sem dependencia de `vcruntime140.dll`.
- Apenas APIs presentes no XP SP3 no codigo do navegador; recursos de Vista+
  sao usados por `GetProcAddress` e exigem verificacao de retorno.

## Estado atual (verificado)

O Visual Studio 2019 Build Tools 14.16 e o componente **WinXP** estao
instalados, e o `Build_Vulto2.bat` ativa `vcvarsall x86 -vcvars_ver=14.16`
com `_USING_V110_SDK71_`. **Ainda assim o executavel nao carrega no XP SP3.**

O `tools\xpcheck.py` encontra 7 imports de Vista+ no binario atual:

```text
KERNEL32.dll!GetLogicalProcessorInformation
KERNEL32.dll!FlsAlloc
KERNEL32.dll!FlsGetValue
KERNEL32.dll!FlsSetValue
KERNEL32.dll!FlsFree
KERNEL32.dll!InitializeCriticalSectionEx
KERNEL32.dll!GetSystemTimePreciseAsFileTime
```

A origem foi confirmada inspecionando as bibliotecas do proprio toolset:

| Biblioteca | APIs de Vista+ referenciadas |
| --- | --- |
| `libucrt.lib` 10.0.10240.0 | `FlsAlloc` (18), `FlsGetValue` (18), `FlsSetValue` (18), `FlsFree` (18), `InitializeCriticalSectionEx` (25) |
| `libucrt.lib` 10.0.26100.0 | as mesmas APIs |
| `libvcruntime.lib` 14.16.27023 | as mesmas APIs (14 ocorrencias cada) |
| `libconcrt.lib` 14.16.27023 | `GetLogicalProcessorInformation` (17) |

`GetSystemTimePreciseAsFileTime` aparece na tabela final depois do link com as
bibliotecas estaticas da CRT e nao e chamada pelo codigo do navegador.

Esses imports sao **estaticos** (entram na tabela de imports do PE), portanto o
carregador do XP falha antes de qualquer codigo rodar. Eles vem da UCRT,
`vcruntime` e `concrt` do MSVC 14.x, nao das chamadas do VultoBrowser.

O componente **C++ Windows XP Support (v141_xp)** troca o SDK do Win32 para o
Windows 7.1A, mas continua linkando a UCRT oficial 10.0.10240.0, que nao e
compativel com XP. A Microsoft nao fornece uma UCRT compativel com XP para
C++17. Gerar um binario XP real exigiria uma de duas alternativas fora do
suporte oficial:

1. Patchar `libucrt.lib`/`libvcruntime.lib` (substituir `Fls*` por TLS e
   `InitializeCriticalSectionEx` por `InitializeCriticalSection`), o que altera
   bibliotecas compartilhadas do Visual Studio e nao e suportado.
2. Usar uma CRT legada (VS2010 ou anterior), incompativel com C++17.

Nenhuma das duas foi aplicada: o projeto mantem o toolset oficial e documenta o
limite em vez de distribuir um binario XP nao validado.

## Toolchains

| Cenario | Script | Toolset | Roda no XP? |
| --- | --- | --- | --- |
| Componente XP instalado | `Build_Vulto2.bat` | VC 14.16 + SDK 7.1A + UCRT 10.0.10240 | nao (UCRT) |
| Sem o componente XP | `Build_Vulto2.bat` | toolset instalado (fallback) | nao |

O `Build_Vulto2.bat` e o unico script de compilacao. Ele prioriza a instalacao
do Visual Studio que tem o componente WinXP, compila com `/MT`, roda os testes
internos e executa `tools\xpcheck.py` como passo 5; o passo 6 grava a
proveniencia do build em `build\build-info.txt`. Se a checagem encontrar
imports bloqueados, o script **avisa e conclui com sucesso** (o executavel
funciona no Windows atual); apenas um PE invalido aborta o build. O relatorio
fica em `build\xp-imports.txt`.

## APIs usadas com cuidado

| Necessidade | Escolha do projeto | Observacao |
| --- | --- | --- |
| Perfil do usuario | `SHGetFolderPathW` | `SHGetKnownFolderPath` e Vista+ |
| Registro | `RegOpenKeyExW` + `RegQueryValueExW` | `RegGetValueW` e Vista+ |
| DPI | `GetProcAddress("SetProcessDPIAware")` | API de Vista; ausente no XP, ignorada |
| Visoes WOW64 | `GetNativeSystemInfo` + flags 64/32 | flags so em sistema x64 |
| Janelas comuns | `SetWindowSubclass` (comctl32) | v5.8 no XP; v6 via manifesto |
| Imagens | GDI+ (gdiplus.dll) | presente no XP SP3 |
| Rede | WinInet + inflater proprio | `INTERNET_OPTION_HTTP_DECODING` e Vista+; gzip/deflate sao decodificados no motor |
| Threads | `CreateThread` + `PostMessage` | sem C++/WinRT ou threadpool |
| Arquivos | `CreateFileW` + `MoveFileExW` | sem `ReplaceFile` de Vista |
| Texto | `_snwprintf_s`, `wcsncpy_s` | fornecidos pela UCRT do MSVC 14.x |

Todas as DLLs de aplicacao importadas existem no XP SP3. O codigo do projeto
tambem evita `PathCch*`, `SHCreateItem*`, `Dwm*`, `Direct2D`, `DirectWrite`,
`GetTickCount64`, `GetSystemTimePreciseAsFileTime`, `InitializeConditionVariable`,
`InitOnce*`, `Fls*`, `SRWLock`, `GetDpiForWindow` e `RegDeleteTreeW`; o que
impede o XP hoje e apenas a CRT estatica do compilador.

O manifesto declara Common Controls 6.0 e `dpiAware=true`; o XP ignora a parte
de DPI e usa o assembly 6.0 instalado no SxS.

## Verificacao de imports

```bat
python tools\xpcheck.py build\VultoBrowser.exe --report build\xp-imports.txt
```

O `Build_Vulto2.bat` executa esse comando a cada build. O script nao usa
dependencias externas, le PE32/PE32+, a tabela de imports e o subsistema. Ele
retorna 0 para binario limpo, 1 para DLL/API bloqueada e 2 para arquivo
invalido. O relatorio mostra ainda a arquitetura, a versao do subsistema e o
resumo consumido por `tools\buildinfo.py`.

## Limitacoes conhecidas

- **Sem binario XP nesta revisao**: o build usa a UCRT oficial, que importa
  APIs de Vista+; o executavel foi compilado e testado apenas no Windows atual.
  Uma UCRT corrigida ou uma toolchain legada ainda precisam ser avaliadas.
- O XP nao tem TLS moderno. Sites que exigem TLS 1.2/1.3, SNI ou cifras novas
  podem falhar; a pagina de erro explica o problema.
- `Content-Encoding: br` (Brotli) nao e suportado; a resposta gera erro
  explicito em vez de bytes invalidos. Codificacoes gzip/deflate empilhadas
  tambem sao recusadas.
- JavaScript roda no Duktape compilado estaticamente, sem depender de APIs de
  Vista+; pode ser desligado nas configuracoes. A revisao 2.2 limita o heap a
  64 MiB, bytecode a 2,5 s por script e 8 s por documento, remove APIs diretas de
  arquivos/processos e restringe fetch/XHR a GET sincrono same-origin. Faltam
  event loop completo, timers/eventos reais, modulos ES, Flexbox/Grid completos,
  animacoes e fontes web. O foco e compatibilidade parcial de HTML/CSS de
  apresentacao, nao equivalencia com Chromium.
- O processo e 32 bits: o teto pratico de memoria e ~2 GB, muito acima dos
  limites internos (8 MB de documento, 300 mil caixas, 24 MB por imagem).
- A validacao em uma maquina ou VM com Windows XP SP3 so faz sentido depois de
  gerar um binario realmente livre de imports de Vista+.
