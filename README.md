# Azure Resource Inventory (ARI)

Este projeto utiliza o módulo **AzureResourceInventory** para gerar inventários de recursos do Azure em formato Excel e diagramas XML.

O script `ari-azure.ps1` conecta-se a um tenant do Azure, identifica as subscriptions habilitadas e permite gerar o inventário de uma, várias ou todas as subscriptions.

## Pré-requisitos

- Windows PowerShell **7.0 ou superior** (`pwsh`)
- Acesso ao tenant e às subscriptions do Azure
- Permissão para consultar os recursos das subscriptions
- Módulo `AzureResourceInventory`
- Módulos `Az.Accounts` necessários para autenticação e consulta das subscriptions
- Acesso de gravação ao diretório `C:\AzureResourceInventory`

## 1. Verificar a versão do PowerShell

Abra o PowerShell 7 executando:

```powershell
pwsh
```

Verifique a versão instalada:

```powershell
$PSVersionTable.PSVersion
```

A versão principal deve ser igual ou superior a `7`.

## 2. Instalar o Azure Resource Inventory

No PowerShell 7, execute:

```powershell
Install-Module -Name AzureResourceInventory -Scope CurrentUser
```

Quando solicitado, confirme a instalação selecionando a opção `Y`.

Verifique se o módulo foi instalado:

```powershell
Get-Module -ListAvailable AzureResourceInventory
```

## 3. Criar o diretório de trabalho

```powershell
New-Item -ItemType Directory -Path "C:\AzureResourceInventory" -Force
Set-Location "C:\AzureResourceInventory"
```

Estrutura esperada:

```text
C:\AzureResourceInventory\
└── ari-azure.ps1
```

## 4. Testar a autenticação no Azure

Ainda no PowerShell 7, autentique-se:

```powershell
Connect-AzAccount
```

Para autenticação em um tenant específico utilizando código de dispositivo:

```powershell
Connect-AzAccount -Tenant "<TENANT-ID>" -UseDeviceAuthentication
```

Confira o contexto ativo:

```powershell
Get-AzContext
```

## 5. Testar o ARI manualmente

Antes de executar o script completo, o inventário pode ser testado diretamente:

```powershell
Invoke-ARI -TenantID "<TENANT-ID>" -SubscriptionID "<SUBS-ID>" -IncludeTags
```

Substitua:

- `<TENANT-ID>` pelo ID do tenant.
- `<SUBS-ID>` pelo ID da subscription.

## 6. Configurar o script

Salve o script com o nome:

```text
C:\AzureResourceInventory\ari-azure.ps1
```

Edite as seguintes variáveis no início do arquivo:

```powershell
$TenantId = "<TENANT_ID>"
$TenantName = "<TENANT_NAME>"
$BaseDir = "C:\AzureResourceInventory"
```

Exemplo:

```powershell
$TenantId = "00000000-0000-0000-0000-000000000000"
$TenantName = "Contoso"
$BaseDir = "C:\AzureResourceInventory"
```

O valor de `$TenantName` também será usado para criar a pasta de saída. Evite caracteres inválidos para nomes de diretórios.

## 7. Executar o script

Acesse o diretório do projeto:

```powershell
Set-Location "C:\AzureResourceInventory"
```

Execute:

```powershell
.\ari-azure.ps1
```

Caso a política de execução bloqueie o arquivo, execute somente para a sessão atual:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
.\ari-azure.ps1
```

## 8. Selecionar as subscriptions

Após a autenticação, o script lista as subscriptions habilitadas e apresenta as seguintes opções:

| Entrada | Comportamento |
|---|---|
| `1` | Gera o inventário da primeira subscription da lista |
| `1,3,4` | Gera inventários separados para as subscriptions selecionadas |
| `All-Separado` | Gera um conjunto de arquivos para cada subscription |
| `All-Junto` | Gera um único conjunto de arquivos contendo todas as subscriptions |

Os números devem corresponder aos índices exibidos pelo script.

## 9. Estrutura de saída

O diretório principal de saída segue o padrão:

```text
C:\AzureResourceInventory\<TENANT_NAME>\
```

Para execuções separadas por subscription:

```text
C:\AzureResourceInventory\<TENANT_NAME>\<SUBSCRIPTION_NAME>\
├── AzureResourceInventory_Report_yyyy-MM-dd_HH-mm-ss.xlsx
└── AzureResourceInventory_Diagram_yyyy-MM-dd_HH-mm-ss.xml
```

Para a opção `All-Junto`:

```text
C:\AzureResourceInventory\<TENANT_NAME>\All\
├── AzureResourceInventory_Report_yyyy-MM-dd_HH-mm-ss.xlsx
└── AzureResourceInventory_Diagram_yyyy-MM-dd_HH-mm-ss.xml
```

## Funcionamento do script

O script executa as seguintes etapas:

1. Exige PowerShell 7 ou superior por meio de `#requires -Version 7.0`.
2. Ativa o modo estrito e interrompe a execução em caso de erro.
3. Verifica se o módulo `AzureResourceInventory` está instalado.
4. Importa o módulo do ARI.
5. Autentica no tenant utilizando Device Authentication.
6. Consulta as subscriptions habilitadas no tenant.
7. Apresenta um menu para seleção das subscriptions.
8. Cria os diretórios de saída.
9. Executa `Invoke-ARI` com inclusão de tags.
10. Renomeia os arquivos Excel e XML usando data e hora.

## Funções principais

### `ConvertTo-SafeFileName`

Substitui caracteres inválidos de nomes de arquivos e diretórios por `_`. É utilizada para transformar o nome da subscription em um nome de pasta seguro.

### `Complete-AriOutputNames`

Localiza os arquivos `.xlsx` e `.xml` gerados na execução atual e padroniza seus nomes com um timestamp.

### `Invoke-AriInventory`

Cria o diretório de saída, executa o `Invoke-ARI` para uma ou mais subscriptions e chama a função responsável pela padronização dos nomes dos arquivos.

## Parâmetros utilizados no `Invoke-ARI`

| Parâmetro | Finalidade |
|---|---|
| `-TenantID` | Define o tenant que será inventariado |
| `-SubscriptionID` | Define uma ou mais subscriptions |
| `-IncludeTags` | Inclui as tags dos recursos no relatório |
| `-ReportName` | Define o nome base do relatório |
| `-ReportDir` | Define o diretório de saída |

## Observação importante sobre a sintaxe do PowerShell

No PowerShell, a continuação de comandos em várias linhas deve utilizar o caractere de crase, `` ` ``, e não a barra invertida `\`.

Exemplo correto:

```powershell
Invoke-ARI `
    -TenantID $TenantId `
    -SubscriptionID $SubscriptionIds `
    -IncludeTags `
    -ReportName $reportName `
    -ReportDir $OutputDir
```

Essa correção também deve ser aplicada às chamadas de `Complete-AriOutputNames`, `Connect-AzAccount` e `Invoke-AriInventory` presentes no script original.

## Solução de problemas

### PowerShell incompatível

Erro relacionado à versão mínima:

```text
The script requires PowerShell 7.0 or later.
```

Abra o script com `pwsh` e confirme a versão:

```powershell
pwsh
$PSVersionTable.PSVersion
```

### Módulo não encontrado

```text
O modulo AzureResourceInventory nao esta instalado.
```

Instale o módulo:

```powershell
Install-Module -Name AzureResourceInventory -Scope CurrentUser
```

### Nenhuma subscription encontrada

```text
Nenhuma subscription habilitada foi encontrada no tenant.
```

Confira o tenant e o contexto autenticado:

```powershell
Get-AzContext
Get-AzSubscription -TenantId "<TENANT-ID>"
```

### Opção inválida

Use somente um dos formatos aceitos:

```text
1
1,3,4
All-Separado
All-Junto
```

### Acesso negado aos recursos

Confirme se a conta autenticada possui, no mínimo, permissão de leitura sobre as subscriptions e os recursos que serão inventariados. A função interna necessária é normalmente atendida pela função RBAC `Reader` no escopo apropriado.

## Segurança

- Não grave senhas, tokens ou segredos no script.
- Mantenha apenas IDs e nomes do tenant nas variáveis de configuração.
- Utilize o fluxo `-UseDeviceAuthentication` quando o login interativo padrão não estiver disponível.
- Restrinja o acesso aos relatórios gerados, pois eles podem conter nomes, IDs, endereços IP, tags e detalhes da infraestrutura Azure.
