# VultoBrowser 2.2 / Menta — notas de entrega

## O que mudou

- JavaScript: heap do Duktape limitado a 64 MiB; timeout cooperativo de 2,5 s por script e 8 s cumulativos por documento; quantidade e bytes de scripts limitados.
- Superfície nativa reduzida: `vulto.readFile`, `vulto.writeFile` e `vulto.exec` não são registrados no ambiente web.
- Rede de scripts: `fetch` e `XMLHttpRequest` aceitam somente GET síncrono, bloqueiam chamadas cross-origin e redirecionamentos para outra origem; a validação usa a origem real do documento, não o valor controlado por `<base href>`.
- Compatibilidade DOM/URL: `location.href` e `location.origin` representam a URL real da página; a URL-base continua sendo usada para resolver links relativos.
- CSS: propriedades personalizadas, `var()` com fallback, Flexbox inicial e Grid de colunas com gaps; propriedades de CSS comuns normalizadas sem alterar maiúsculas/minúsculas de `--custom-properties`.
- Layout: correção na medição transversal do Flexbox e testes de geometria de Flexbox/Grid.
- Testes de regressão: removem dependências de APIs privilegiadas e cobrem timeout, excesso de heap, CORS simplificado, redirecionamentos, XHR POST e tentativa de usar `<base href>` para contornar a origem.

## Estado de validação

- `tools/audit_source.py`: analisou 101 arquivos-fonte; não encontrou funções de string inseguras ou chamadas de sistema marcadas pelo analisador. Há 12 ocorrências que pedem revisão manual, listadas em `build/audit-static-2.2.txt`; várias são alocações explícitas, gerenciamento de memória do Duktape e `ShellExecuteW` para integração com navegadores externos, não falhas confirmadas.
- `clang++ -fsyntax-only` passou para CSS, JavaScript/Duktape e módulos HTML/layout que puderam ser compilados com stubs Win32 de teste.
- Um harness portátil de layout passou em nove verificações de largura, altura, alinhamento/gap de Flexbox/Grid e `var()`.
- Os scripts Python de ferramentas passaram em `py_compile`.
- **Não foi possível compilar o executável nem executar a suite nativa de testes Windows neste ambiente Linux**, pois não há MSVC nem Windows SDK disponíveis. Execute `Build_Vulto2.bat` e `run_tests.bat` em Windows antes de distribuir o binário.

## Como compilar e testar no Windows

1. Extraia o ZIP e abra um Prompt de Comando com Visual Studio/Windows SDK instalados.
2. Execute `Build_Vulto2.bat`.
3. Confirme que o relatório `build/test-report.txt` termina sem falhas.
4. Execute `run_tests.bat` para repetir a suite.

O ZIP é deliberadamente uma **entrega de código-fonte**, sem `VultoBrowser.exe`: o executável presente no arquivo original era da versão anterior e não foi apresentado como se contivesse as alterações 2.2.

## Limitações conhecidas

Menta continua sendo um motor próprio e parcial; não equivale a Blink, Gecko ou WebKit. Flexbox/Grid não implementam todos os algoritmos de especificação; JavaScript não tem event loop, módulos ES, timers completos nem eventos DOM reais. Chamadas de rede de JavaScript são síncronas e podem bloquear a UI até o timeout. A restrição same-origin é uma política conservadora local, não implementação completa de CORS. Esta auditoria não é certificação de segurança nem substitui testes no Windows.
