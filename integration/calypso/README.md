# Calypso como motor opcional (experimental)

Esta ponte usa uma cópia local do Calypso como um segundo backend; ela não altera nem incorpora recursos ao runtime original deste repositório. Os jogos e suas atualizações continuam na máquina do usuário. A ponte foi preparada com o ZIP Calypso-main, revisão informada pelo ZIP `89c066c2de3cec071644d2294c1e733bcefdc1a1`. Mantenha os avisos e licenças do Calypso e de seus componentes na cópia original.

No Windows, extraia o Calypso, coloque seu disco BCUS98106 extraído em `Calypso-main\game\disc\PS3_GAME` (incluindo PARAM.SFO e USRDIR) e instale os requisitos do README do Calypso: Python 3.11+, Rust, LLVM/clang-cl, CMake, Ninja e Visual Studio Build Tools com C++. O próprio setup baixa dependências e atualizações oficiais; ele pode demorar e requer espaço de armazenamento. Consulte os scripts do Calypso antes de executá-los.

Na raiz deste repositório, ajuste o caminho e execute:

```powershell
python integration/calypso/calypso_bridge.py status --calypso "C:\caminho\Calypso-main"
python integration/calypso/calypso_bridge.py setup --calypso "C:\caminho\Calypso-main"
python integration/calypso/calypso_bridge.py play --calypso "C:\caminho\Calypso-main"
```

O setup não gera Evil HD por padrão; acrescente `--evil-hd` para solicitar. Ele executa o setup original do Calypso e usa seu próprio diretório de trabalho, configurações e saves. O projeto original e o site não são substituídos. Uma checagem positiva de PARAM.SFO é apenas verificação preliminar: não valida integridade ou compatibilidade completa do jogo. O arquivo `engine/newcars.pack` e SDKs opcionais não estão no ZIP, conforme README do Calypso; recursos correspondentes podem faltar.

Testes locais: `python -m unittest discover -s integration/calypso -p 'test_*.py' -v`. Não comprovam build Windows, execução, gráficos, som ou jogabilidade. Calypso inclui interpretador SPU como alternativa; não há certificação de execução 100% sem interpretação. Essa ponte não fornece nem distribui arquivos do jogo.
