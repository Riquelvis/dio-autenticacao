# Autenticação e detecção de tentativas em FTP, DVWA e SMB

Projeto de `riquelvis` para o desafio da DIO sobre força bruta com Kali Linux e Medusa. As capturas documentam os resultados observados no laboratório. O exercício complementar usa **dados sintéticos** para demonstrar a detecção de falhas de autenticação.

## Ambiente do laboratório

Usei o Kali Linux e o Metasploitable 2 em duas VMs do VirtualBox, conectadas ao mesmo adaptador *host-only*. O Metasploitable 2, no endereço `192.168.56.101`, hospedava o serviço FTP, o DVWA e o serviço SMB testados no laboratório. [Redes virtuais no VirtualBox](https://docs.oracle.com/en/virtualization/virtualbox/7.2/user/networkingdetails.html)

## Evidências do laboratório

### FTP — autenticação confirmada pelo servidor

Depois que o Medusa sinalizou sucesso no FTP, conferi o resultado com o cliente FTP do Kali. O servidor respondeu `230 Login successful` e a sessão abriu no prompt `ftp>`. Esse foi o ponto até o qual validei o acesso.

![Resultado do Medusa e confirmação de login pelo cliente FTP no Kali](<Prints - DIO/FTP.png>)

*Figura 1 — O cliente FTP exibe a confirmação de login do servidor em `192.168.56.101`.*

### DVWA — rejeição, teste automatizado e validação manual

Comecei verificando como o DVWA respondia a um login inválido. O navegador recebeu um redirecionamento HTTP `302` e depois carregou a página com `200`. A página exibia `Login failed`, mostrando que o formulário havia rejeitado a tentativa.

![Formulário DVWA em 192.168.56.101 exibindo Login failed](<Prints - DIO/DVWA-ERRO.png>)

*Figura 2 — O formulário exibe a mensagem de falha após o redirecionamento.*

No teste automatizado, o Medusa marcou combinações diferentes para a mesma conta como bem-sucedidas. Diante dessa inconsistência, classifiquei o resultado como inconclusivo.

![Terminal da execução do Medusa durante o teste no DVWA](<Prints - DIO/DVWA.png>)

*Figura 3 — Registro da execução automatizada no DVWA, com resultado inconclusivo.*

Em uma validação manual separada, o navegador abriu a página interna do DVWA. A aplicação identificou a conta autenticada e exibiu a opção **Logout**.

![Página interna do DVWA com a mensagem de sessão autenticada e a opção Logout](<Prints - DIO/DVWA-SUCESSO.png>)

*Figura 4 — Sessão do DVWA confirmada manualmente pelo navegador.*

### SMB — resultado do teste e listagem de compartilhamentos

Durante o teste de SMB, o Medusa sinalizou um resultado positivo. Em seguida, consultei os compartilhamentos com o cliente SMB do Kali, e o servidor em `192.168.56.101` retornou a lista.

![Resultado reportado pelo Medusa para o serviço SMB](<Prints - DIO/SMB.png>)

*Figura 5 — Resultado sinalizado pelo Medusa durante o teste de SMB.*

![Terminal de riquelvis no Kali com os compartilhamentos apresentados pelo servidor SMB em 192.168.56.101](<Prints - DIO/SMB-2.png>)

*Figura 6 — Lista de compartilhamentos retornada pelo servidor SMB.*

A validação independente chegou até a listagem. Permissões de leitura e gravação, acesso administrativo e enumeração de contas ficaram sem comprovação nessas capturas.

## Padrões observados e controles

| Cenário | Hipótese observável nos registros | Mitigação a verificar |
| --- | --- | --- |
| FTP | Falhas concentradas em uma conta em pouco tempo são compatíveis com adivinhação de senha. | Substituir FTP por SFTP quando houver necessidade de transferência e desativar o serviço legado. Verificar por inventário e pelos registros de transferência que o fluxo migrou. O FTP tradicional envia senhas em texto claro. [RFC 2577](https://datatracker.ietf.org/doc/html/rfc2577) |
| Web (DVWA como referência) | Falhas repetidas para a mesma conta podem indicar tentativas automatizadas no formulário. O resultado precisa vir do registro de autenticação da aplicação, pois o código HTTP isolado pode ser ambíguo. | Aplicar limitação de tentativas por conta, usar a origem como sinal complementar e habilitar MFA quando disponível. Verificar que o controle entra em ação e que uma sessão legítima continua possível. [OWASP — Authentication Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/Authentication_Cheat_Sheet.html) |
| SMB | Uma origem com falhas em várias contas é compatível com *password spraying*, que tenta uma mesma senha ou poucas senhas em muitas contas. O conteúdo da senha fica fora da telemetria. | Restringir o acesso SMB às redes autorizadas, rever contas e permissões desnecessárias e alertar para falhas que atinjam várias contas. Em Windows, o evento 4625 registra falhas de logon. Em Samba, a fonte a consultar é o registro do próprio serviço. [Microsoft — evento 4625](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4625) · [ACSC — detecção em Active Directory](https://www.cyber.gov.au/publication/detecting-and-mitigating-active-directory-compromises) |

A **enumeração de usuários** busca descobrir quais contas existem. No exemplo web, uma medida defensiva é retornar mensagens genéricas para falhas de autenticação. No exemplo SMB, a lista fictícia de contas veio do próprio CSV, representando um inventário previamente autorizado. O procedimento analisa eventos gravados e não consulta contas em rede. [OWASP — respostas a falhas de autenticação](https://cheatsheetseries.owasp.org/cheatsheets/Authentication_Cheat_Sheet.html#authentication-responses)

## Reproduzir a análise de eventos sintéticos

Na pasta do projeto, execute com PowerShell 7:

```powershell
pwsh -NoProfile -File ./analisar-eventos.ps1
```

O script lê [eventos.csv](eventos.csv) e filtra as falhas. Cada serviço do CSV representa uma amostra independente de até cinco minutos. As regras contam, em cada amostra, ao menos três falhas para uma conta em FTP ou Web, e ao menos três contas distintas com falhas para uma origem em SMB. Os limiares são didáticos. Uma implementação contínua precisaria aplicar uma janela temporal aos eventos recebidos.

Os campos são horário UTC, serviço, origem, conta e resultado. As origens são endereços reservados para documentação, e os nomes das contas são fictícios. O *dataset* inclui um sucesso web e um erro isolado em FTP como controles. [OWASP — Logging Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/Logging_Cheat_Sheet.html)

## Resultados do conjunto sintético

| Serviço | Resultado no conjunto sintético |
| --- | --- |
| FTP | 3 falhas para `ftp-teste`. A conta `ftp-controle` tem apenas uma falha e fica fora do alerta. |
| Web | 3 falhas para `web-teste`. O evento de sucesso da mesma conta fica fora da contagem. |
| SMB | 4 falhas em 3 contas distintas a partir de `203.0.113.30`. A repetição em uma conta aumenta o total de falhas sem aumentar o total de contas. |

Os três alertas mostram que o detector reconhece os padrões definidos no exercício. Em uma investigação, é possível correlacionar falhas com eventos de sucesso, origem, conta e sessão registrada no servidor. O sucesso web no CSV é um controle usado para verificar a contagem. Os eventos do CSV foram construídos para o exercício.

## Reflexão

Uma regra centrada apenas em falhas por conta encontraria os exemplos de FTP e Web, mas deixaria passar o cenário SMB deste exercício. Contar contas distintas por origem cobre essa diferença. Ainda assim, um IP compartilhado pode reunir erros de usuários legítimos. Horário, dispositivo e registros de sessão ajudam a decidir se o alerta merece investigação adicional.
