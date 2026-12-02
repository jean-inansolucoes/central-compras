#include 'totvs.ch'
#include 'topconn.ch'
#include 'fwmvcdef.ch'
#include 'tbiconn.ch'
#include 'tbicode.ch'

#define CEOL Chr(13)+Chr(10)
#define SIZE_FIELD 0.5							// Proporção em relação ao tamanho real dos campos em relação ao espaço que deve utilizar na tela da grid de produtos

// Uso do indicador de produto (SBZ) por empresa + filial, conforme o parâmetro MV_ARQPROD (U_JSUSASBZ) - static de
// escopo de arquivo, para ler o parâmetro uma única vez por filial durante a execução
Static hArqPrd

/*/{Protheus.doc} JSGETVER
Retorna a versão do aplicativo.
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 30/08/2024
@return character, cDetVer
/*/
user function JSGETVER()

    local cDetVer := "" as character
    local aDetVer := {} as array
    aDetVer := U_JSDETVER()
    cDetVer := aDetVer[len(aDetVer)][1] /* cDictVersion */ +'.'+;
                aDetVer[len(aDetVer)][2] /* cAppVersion */+' ('+;
                aDetVer[len(aDetVer)][3] /* cDate */+')'
return cDetVer

/*/{Protheus.doc} JSDICVER
Retorna a versão do dicionário de dados e da rotina que está em uso
@type function
@version 12.1.2410
@author Jean Carlos Pandolfo Saggin
@since 20/01/2026
@return character, cDicVer
/*/
user function JSDICVER()
    local cDicVer := "" as character
    local aDetVer := {} as array
    aDetVer := U_JSDETVER()
    cDicVer := aDetVer[len(aDetVer)][1]
return cDicVer

/*/{Protheus.doc} JSDETVER
Função com detalhamento das versões do aplicativo.
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 30/08/2024
@return array, aDetVer
/*/
user function JSDETVER()

    local aDetVer := {} as array
    aAdd( aDetVer, { '01','0001','18/09/2024', 'Versão inicial do Painel de Compras' } )
    aAdd( aDetVer, { '02','0002','20/09/2024', 'Permite informar valor de frete ao pedido de compra e também informar um código de transportadora relacionado ao processo.' } )
    aAdd( aDetVer, { '02','0003','20/09/2024', 'Permitir informar frete em percentual' } )
    aAdd( aDetVer, { '02','0004','21/09/2024', 'Permitir editar alíquota de IPI diretamente no carrinho' } )
    aAdd( aDetVer, { '02','0005','03/10/2024', 'Liberar edição de campos para simulação de preço na tela de consulta de notas' } )
    aAdd( aDetVer, { '03','0006','06/10/2024', 'Permitir definir índice de lucro desejável por produto' } )
    aAdd( aDetVer, { '04','0001','16/10/2024', 'Controle de execução do JOB de recálculo dos índices individuais dos produtos' } )
    aAdd( aDetVer, { '04','0002','17/10/2024', 'Painel de Compras Multi-Filial' } )
    aAdd( aDetVer, { '05','0001','12/11/2024', 'Adaptação para release 12.1.2410 usando smartclient webapp' } )
    aAdd( aDetVer, { '05','0002','13/11/2024', 'Novo formato de filtros, remodelagem da engine de cálculos e substituição de componentes obsoletos' } )
    aAdd( aDetVer, { '05','0003','13/11/2024', 'Workflow automático para fornecedor' } )
    aAdd( aDetVer, { '06','0001','21/11/2024', 'Adição de rotina para recálculo manual dos índices dos produtos, adequações de consultas do recálculo por JOB' } )
    aAdd( aDetVer, { '07','0001','02/01/2025', 'Novas melhorias no motor de cálculo de necessidade de compra, workflow de ruptura, nova feature de formação de preços' } )
    aAdd( aDetVer, { '07','0002','03/01/2025', 'Ajustar máscara do campo consumo médio e ajustado query de consulta de pedidos em carteira' } )
    aAdd( aDetVer, { '07','0003','13/01/2025', 'Ajuste refresh da tela de formação de preços, acesso a formação de preços pelo documento de entrada, '+;
                                                'alinhamento de labels na tela de formação de preços.' } )
    aAdd( aDetVer, { '08','0001','14/01/2025', 'Incluído tratativa a parâmetro para indicar se o usuário tem acesso para gravar novo preço de venda, '+;
                                                'Ajuste na chamada do botão Tornar Padrão para gravar o conteúdo e fazer refresh corretamente.' } )
    aAdd( aDetVer, { '08','0002','15/01/2025', 'Ajuste do filtro por grupo de produto, implementação de tela para detalhamento do consumo do produto.' } )
    aAdd( aDetVer, { '09','0001','16/01/2025', 'Rotina para formação de preços separada do Documento de Entrada.' } )
    aAdd( aDetVer, { '09','0002','20/01/2025', 'Edição de browse para permitir ocultar campos desnecessários do browse conforme necessidade do usuário.' } )
    aAdd( aDetVer, { '09','0003','20/01/2025', 'Valida resolução de tela utilizada pelo equipamento.' } )
    aAdd( aDetVer, { '09','0004','21/01/2025', 'Melhorias gráficas na tela de formação de preços para evitar distorção de componentes.' } )
    aAdd( aDetVer, { '09','0005','21/01/2025', 'Ajuste na tela de visualização de saídas para evitar falha no cálculo de média quando o produto não contém movimentações no período analisado.' } )
    aAdd( aDetVer, { '10','0001','21/01/2025', 'Adicionado parâmetro nas configurações indicar se a empresa vai considerar o empenho para obter o saldo atual de estoque.' } )
    aAdd( aDetVer, { '11','0001','23/01/2025', 'Implementado novo índice na tabela SF1 para agilizar abertura da tela de formação de preços' } )
    aAdd( aDetVer, { '11','0002','24/01/2025', 'Realizado ajuste para permitir que usuário informe o centro de custos durante fechamento do carrinho de compra' } )
    aAdd( aDetVer, { '11','0003','06/02/2025', 'Implementado impressão de relatório do browse de produtos' } )
    aAdd( aDetVer, { '11','0003','08/02/2025', 'Incluído botão para desconsiderar produto do MRP' } )
    aAdd( aDetVer, { '12','0001','13/02/2025', 'Remover campos de empresa e filial da tabela de parâmetros gerais, trazer ultimo diretório utilizado na rotina de transferência '+;
                                                'de arquivos do server para o cliente e do cliente para o server.' } )
    aAdd( aDetVer, { '12','0002','13/02/2025', 'Implementado função para obter vínculo entre produto x fornecedor através de arquivo .csv' } )
    aAdd( aDetVer, { '12','0003','14/02/2025', 'Implementação de conexão com banco web para obter dados de configurações por meio de API, '+;
                                                'remoção de função de copia para servidor e cópia para diretório local' } )
    aAdd( aDetVer, { '12','0004','18/02/2025', 'Adicionado funcionalidade para permitir eliminar resíduo de um determinado produto quando o fornecedor não vai mais atendê-lo.' } )
    aAdd( aDetVer, { '12','0005','20/02/2025', 'Correção de bug ao excluir o último pedido listado na tela de pedidos em aberto para o produto' } )
    aAdd( aDetVer, { '12','0006','20/02/2025', 'Ajuste de bug no browse de fornecedores ao alterar leadtime informado' } )
    aAdd( aDetVer, { '12','0007','20/02/2025', 'Adicionado proporção de 60% para o tamanho das colunas do browse de produtos em relação ao tamanho físico do campo no dicionário de dados' } )
    aAdd( aDetVer, { '12','0008','20/02/2025', 'Ajuste para o sistema trazer o lead-time default do fornecedor quando não houver leadtime definido para o produto' } )
    aAdd( aDetVer, { '12','0009','21/02/2025', 'Ajuste de espaçamento no código do fornecedor na função de importação da relação de produto versus fornecedor' } )
    aAdd( aDetVer, { '12','0010','22/02/2025', 'Alteração para que, quando o produto for colocado no carrinho por meio do alt+x, a linha do grid de produtos seja atualizada' } )
    aAdd( aDetVer, { '12','0011','22/02/2025', 'Permitir alterar a quantidade diretamente no campo do browse do produto quando não for utilizado compra multi-filial' } )
    aAdd( aDetVer, { '13','0001','21/02/2025', 'Implementação do conceito de perfis de cálculo' } )
    aAdd( aDetVer, { '13','0002','25/02/2025', 'Vínculo de perfil de cálculo com o produto para recálculos via JOB' } )
    aAdd( aDetVer, { '13','0003','25/02/2025', 'Vínculo automático de produto versus fornecedor ao informar fornecedor e loja na linha do produto' } )
    aAdd( aDetVer, { '13','0004','26/02/2025', 'Ajuste para corrigir error-log durante recálculo de índices por produto através de JOB' } )
    aAdd( aDetVer, { '13','0006','27/02/2025', 'Correção do cálculo de dias úteis para elaboração da média diária de compras' } )
    aAdd( aDetVer, { '14','0001','27/02/2025', 'Configuração para eliminação automática do histórico de cálculo de compras por produto' } )
    aAdd( aDetVer, { '14','0002','27/02/2025', 'Permitir informar observações por item no pedido de compras, trazer condição de pagamento pré-definida para o fornecedor' } )
    aAdd( aDetVer, { '14','0003','27/02/2025', 'Adicionados dois novos pontos de entrada que permitem manipular o aCols e o aHeader do carrinho de compras' } )
    aAdd( aDetVer, { '14','0004','27/02/2025', 'Ajustado funções internas de cálculo para considerar a variável Estoque Mínimo nos cálculos de duranção do estoque' } )
    aAdd( aDetVer, { '14','0005','27/02/2025', 'Trazer preço de tabela, quando o produto estiver em uma tabela de preços do fornecedor' } )
    aAdd( aDetVer, { '14','0006','02/03/2025', 'Removido validação de resolução de tela após reprogramação do dimensionamento de objetos' } )
    aAdd( aDetVer, { '14','0007','04/03/2025', 'Permitir alteração da quantidade para itens com pedidos bloqueados para análise' } )
    aAdd( aDetVer, { '14','0008','06/03/2025', 'Implementado rastreio de posicionamento de colunas de modo dinâmico para vetores do carrinho de compras' } )
    aAdd( aDetVer, { '14','0009','06/03/2025', 'Permitir informar quantidade zerada no campo de quantidade bloqueada.' } )
    aAdd( aDetVer, { '14','0010','06/03/2025', 'Ajuste de dimensionamento dos componentes da tela do carrinho de compras' } )
    aAdd( aDetVer, { '14','0011','07/03/2025', 'Correção de falha no momento da troca de fornecedor do carrinho em que o sistema não substitui o campo da loja' } )
    aAdd( aDetVer, { '14','0012','07/03/2025', 'Restauração de atalhos da tela principal após acessar tela de pedidos em aberto' } )
    aAdd( aDetVer, { '14','0013','07/03/2025', 'Abertura de Ponto de Entrada para gravação de campos adicionais no pedido de compra' } )
    aAdd( aDetVer, { '14','0014','14/03/2025', 'Abertura de Ponto de entrada para manipulação do saldo atual de estoque e ajustes pontuais para utilização da segunda unidade de medida no carrinho de compra' } )
    aAdd( aDetVer, { '14','0015','17/03/2025', 'Correção de denominação de alíases em cláusulas SQL em brancos SQLServer' } )
    aAdd( aDetVer, { '14','0016','18/03/2025', 'Permitir edição de campos de valor unitário e quantidade na segunda unidade de medido por meio do carrinho de compras' } )
    aAdd( aDetVer, { '14','0017','20/03/2025', 'Ajuste na regra para exibir apenas produtos com risco de ruptura e inclusão de totalizadores quantitativos pela primeira e segunda unidade de medida no carrinho.' } )
    aAdd( aDetVer, { '14','0018','20/03/2025', 'Correção de falha na execauto do pedido de compra' } )
    aAdd( aDetVer, { '14','0019','20/03/2025', 'Correção de error-log ao alterar o índice de IPI do produto no carrinho' } )
    aAdd( aDetVer, { '14','0020','20/03/2025', 'Permitir consultar fornecedores ligados ao produto' } )
    aAdd( aDetVer, { '14','0021','26/03/2025', 'Validações para evitar error-log ao tentar acessar funções auxiliares sem produtos carregados no browse' } )
    aAdd( aDetVer, { '14','0022','26/03/2025', 'Correção de error-log ao acessar rotina de consulta de empenhos' } )
    aAdd( aDetVer, { '14','0023','29/03/2025', 'Ajuste na função de replicação de dados do carrinho para que o sistema atualize os demais campos além dos que estão sendo replicados' } )
    aAdd( aDetVer, { '15','0001','03/04/2025', 'Ajuste da forma de leitura do frete complementar dos documentos de entrada e também valor financeiro adicional agregado ao custo do produto' } )
    aAdd( aDetVer, { '15','0002','08/04/2025', 'Ajustes na função de replicação de dados por meio do atalho CTRL_R para que todos os gatilhos do carrinho de compras sejam disparados, '+;
                                               'Ajuste do processo de vínculo de produto com fornecedor para ignorar quando uma das informações (fornecedor ou loja estiverem vazios), '+;
                                               'Força escolha de um fornecedor quando usuário tentar adicionar ao carrinho um produto sem fornecedor, ' +;
                                               'Permite remover vínculo de produto x fornecedor através da tela de seleção de fornecedor.' } )
    aAdd( aDetVer, { '16','0001','12/04/2025', 'Adequado rotina para ser possível gerar solicitação de compras a partir do painel.' } )
    aAdd( aDetVer, { '16','0002','16/04/2025', 'Criado tela para consulta de solicitações pendentes' } )
    aAdd( aDetVer, { '16','0003','22/04/2025', 'Inclusão de gatilho no campo de alteração de fornecedor para atualizar preço de compra sugerido' } )
    aAdd( aDetVer, { '16','0004','25/04/2025', 'Ajuste da formulação da rotina de formação de preços para considerar o percentual de acréscimo financeiro apenas após todos os outros custos' } )
    aAdd( aDetVer, { '16','0005','05/05/2025', 'Ajuste para permitir usuário informar comprador no momento da inclusão da solicitação de compra' } )
    aAdd( aDetVer, { '16','0006','05/05/2025', 'Ajustado para permitir informar desconto no pedido de compras' } )
    aAdd( aDetVer, { '16','0007','06/05/2025', 'Adição regra para disparo de workflow ao comprador quando ocorrer inclusão de solicitação com comprador já definido' } )
    aAdd( aDetVer, { '16','0008','07/05/2025', 'Ajuste de algoritmo para definir melhor fornecedor quando usuário pesquisar por um fornecedor em específico' } )
    aAdd( aDetVer, { '16','0009','10/05/2025', 'Ajuste de falha no somatório do estoque quando compra multi-filial' } )
    aAdd( aDetVer, { '16','0010','11/05/2025', 'Permitir excluir pedidos de filial diferente da que o usuário estiver posicionado' } )
    aAdd( aDetVer, { '16','0011','12/05/2025', 'Adicionar configuração para usuário poder informar transportadora ou fornecedor atrelado ao frete no pedido de compra' } )
    aAdd( aDetVer, { '16','0012','13/05/2025', 'Ajustado tratativa de geracão do pedido para que o mesmo seja sempre gerado na filial em que o usuário está posicionado, porém, com entrega na filial de destino quando a compra é multi-filial' } )
    aAdd( aDetVer, { '16','0013','14/05/2025', 'Adição de somatório totalizador na tela de edição de quantidades quando a compra for multi-filial' } )
    aAdd( aDetVer, { '16','0014','15/05/2025', 'Ajuste do cálculo do ICMS na formação de preço, redistribuição dos componentes da tela de formação de preço com FWDefSize' } )
    aAdd( aDetVer, { '16','0015','16/05/2025', 'Alteração de sinal (positivo/negativo) quando houver crédito de imposto na entrada (formação de preços)' } )
    aAdd( aDetVer, { '16','0016','16/05/2025', 'Adição do ponto de entrada PEPNC05 para permitir manipular as colunas do browse de produtos' } )
    aAdd( aDetVer, { '16','0017','04/08/2025', 'Ajuste no recálculo de índices por produto para evitar falha quando término do cálculo ocorre no dia seguinte' } )
    aAdd( aDetVer, { '16','0018','19/08/2025', 'Novos campos na tabela de empenhos do produto' } )
    aAdd( aDetVer, { '17','0001','20/08/2025', 'Implementação de novo layout de pedido de compras' } )
    aAdd( aDetVer, { '17','0002','22/08/2025', 'Alterado tratativas para gravação de pedido na filial de entrega ao invés de utilizar campo filial de destino' } )
    aAdd( aDetVer, { '17','0003','10/09/2025', 'Implementado melhoria para exibir detalhamentos no gráfico de análise de médias mensais' } )
    aAdd( aDetVer, { '17','0004','11/09/2025', 'Melhoria para permitir impressão dos dados de detalhamento do gráfico de médias' } )
    aAdd( aDetVer, { '17','0005','11/09/2025', 'Ajustes pontuais no relatório de pedido para exibir o grupo de compra do produto e também corrigido falha de impressão dos dados do transportador' } )
    aAdd( aDetVer, { '17','0006','12/09/2025', 'Adição de botão para consulta do kardex do produto na tela principal' } )
    aAdd( aDetVer, { '17','0007','12/09/2025', 'Correção de falha durante gravação da observação quando compra multi-filial.' } )
    aAdd( aDetVer, { '18','0001','23/09/2025', 'Criado função "Continuar de onde parou..."' } )
    aAdd( aDetVer, { '18','0002','25/09/2025', 'Ajustes na rotina de formação de preços no processo de simulação de preço de venda' } )
    aAdd( aDetVer, { '18','0003','30/09/2025', 'Adição de função Executar que permite rodar scripts em sintaxe SQL ou funções advpl através da interface do usuário' } )
    aAdd( aDetVer, { '18','0004','30/09/2025', 'Criação de PE para substituição de produto na formação de preços' } )
    aAdd( aDetVer, { '18','0005','02/10/2025', 'Corrigido falha que fazia com que, nos pedidos multi-filiais, ao editar as quantidades por filial, o sistema atualizasse o browse de produtos por completo.' } )
    aAdd( aDetVer, { '18','0006','03/10/2025', 'Removido do execauto do pedido de compra, o campo C7_DESCRI, para evitar validação padrão sobre o campo que, hora ou outra, apresentava inconsistências.' } )
    aAdd( aDetVer, { '18','0007','04/10/2025', 'Corrigido cálculo do valor total do pedido de compra na tela do carrinho devido a erro no cálculo do valor do IPI individual de cada produto.' } )
    aAdd( aDetVer, { '18','0008','06/10/2025', 'Ajuste para leitura e exibição do cálculo do IPI quando empresa tem crédito na entrada.' } )
    aAdd( aDetVer, { '18','0009','20/10/2025', 'Correção de error-log na rotina de execução automática do cálculo de índices por produto' } )
    aAdd( aDetVer, { '18','0010','29/10/2025', 'Ajuste da quebra de página no relatório do pedido de compra que estava suprimindo alguns itens' } )
    aAdd( aDetVer, { '18','0011','30/10/2025', 'Habilitado configuração que torna opcional o uso da nova versão do relatório do pedido de compra em PDF' } )
    aAdd( aDetVer, { '18','0012','31/10/2025', 'Correção de bug que impede a criação de novos campos via PE no carrinho de compras' } )
    aAdd( aDetVer, { '18','0013','26/11/2025', 'Adição de cláusula para ignorar documentos de venda/transferência entre empresas do mesmo grupo no processo de formação de preços' } )
    aAdd( aDetVer, { '18','0014','01/12/2025', 'Ajuste no somatório do pedido de compras quando impresso por meio do modelo padrão do Painel.' } )
    aAdd( aDetVer, { '18','0015','01/12/2025', 'Ajuste na disposição da grid de produtos para permitir ao usuário arrastar para o lado utilizando mouse' } )
    aAdd( aDetVer, { '18','0016','02/12/2025', 'Ajuste de espaçamento dos campos da grid de produtos para melhor aproveitamento de espaço da tela' } )
    aAdd( aDetVer, { '18','0017','04/12/2025', 'Ajustado cálculo de dias para consumo médio quando tipo de período analisado for Dias Corridos' } )
    aAdd( aDetVer, { '18','0018','05/12/2025', 'Criado ponto de entrada para permitir que o cliente altere configurações dos campos da grid de acordo com sua necessidade' } )
    aAdd( aDetVer, { '18','0019','05/12/2025', 'Adicionado regra de ordenação no grid de produtos para que o sistema sempre traga os dados ordenados pela descrição' } )
    aAdd( aDetVer, { '18','0020','20/01/2026', 'Ajuste para exibir código do produto em que está sendo formado o preço de venda junto da descrição do mesmo' } )
    aAdd( aDetVer, { '18','0021','20/01/2026', 'Permitir acessar o kardex do produto por dentro da tela de formação de preços' } )
    aAdd( aDetVer, { '18','0022','20/01/2026', 'Permitir salvar índice padrão para IPI de saída na tela de formação de preços.' } )
    aAdd( aDetVer, { '18','0023','21/01/2026', 'Adicionado tratativa para que a rotina delimite a quantidade de análise de giro dos produtos quando o tempo '+;
                                                'configurado for maior do que o tempo de operações da unidade' } )
    aAdd( aDetVer, { '18','0024','22/01/2026', 'Aumentado para 5 o tamanho do campo de lead-time calculado para o fornecedor' } )
    aAdd( aDetVer, { '18','0025','22/01/2026', 'Ajuste na impressão do pedido de compra que está saindo com números diferentes quando possui mais que uma página' } )
    aAdd( aDetVer, { '18','0026','23/01/2026', 'Removido obrigatoriedade do nome do fornecedor e do nome do produto na importação do arquivo de produto x fornecedor' } )
    aAdd( aDetVer, { '19','0001','26/01/2026', 'Implantação de tabelas externas ao contexto do Painel de Compras em substituição à tabelas presentes no dicionário de dados' } )
    aAdd( aDetVer, { '19','0002','02/02/2026', 'Adicionado campo de valor de venda na tela de análise de produtos para compra.' } )
    aAdd( aDetVer, { '19','0003','26/02/2026', 'Permitido a usuário visualizar documentos de todas as filiais na tela principal da formação de preços' } )
    aAdd( aDetVer, { '19','0004','26/02/2026', 'Implementado função para criação de campo automática, desde que o acesso seja em modo exclusivo à tabela' } )
    aAdd( aDetVer, { '19','0005','26/02/2026', 'Implementado regra para permitir definir no fornecedor se o mesmo deve ou não entrar na formação de preços.' } )
    aAdd( aDetVer, { '19','0006','12/03/2026', 'Criado ponto de entrada PEPNC08 para permitir alterar querys de cálculos dos produtos' } )
    aAdd( aDetVer, { '19','0007','13/03/2026', 'Adicionado data do último cálculo dos produtos para aparecer no cabeçalho do grid de produtos' } )
    aAdd( aDetVer, { '19','0008','20/03/2026', 'Ajuste na gravação do código da transportadora no pedido de venda' } )
    aAdd( aDetVer, { '19','0009','01/04/2026', 'Criado ponto de entrada PEPNC09 para permitir guardar os dados do produto antes de alterar seu preço' } )
    aAdd( aDetVer, { '19','0010','08/04/2026', 'Corrigido validação inconsistente do ambiente do Supabase' } )
    aAdd( aDetVer, { '19','0011','10/04/2026', 'Adição do termo "SmartSupply" na descrição dos índices de produtos' } )
    aAdd( aDetVer, { '19','0012','22/04/2026', 'Adição de botão na rotina de formação de preços para ignorar fornecedor' } )
    aAdd( aDetVer, { '19','0013','22/04/2026', 'Ajustado leitura do campo de lucro na tela de formação de preços para que o sistema entenda o valor individualmente para cada produto' } )
    aAdd( aDetVer, { '19','0014','28/04/2026', 'Correção da leitura da última nota de entrada para o produto na tela de formação de preços' } )
    aAdd( aDetVer, { '19','0015','28/04/2026', 'Remoção de variáveis estáticas declaradas e não utilizadas' } )
    aAdd( aDetVer, { '19','0016','28/04/2026', 'Tratativas iniciais para processamento dos produtos usando conceito Demand Driven MRP' } )
    aAdd( aDetVer, { '19','0017','11/05/2026', 'Adição de telas adicionais para melhor detalhamento de dados das análises dos produtos do tipo PA' } )
    aAdd( aDetVer, { '19','0018','15/05/2026', 'Adição de tela para exibição de detalhes das necessidades de suprimentos das MPs para fabricação dos PAs' } )
    aAdd( aDetVer, { '19','0019','21/05/2026', 'Geração automática de OPs' } )
    aAdd( aDetVer, { '19','0020','24/05/2026', 'Correção de error-log no momento da seleção de fornecedor pelo atalho F4' } )
    aAdd( aDetVer, { '19','0021','24/05/2026', 'Correção de error-log ao tentar substituir fornecedor de um pedido após o mesmo já estar em um carrinho de compra de outro fornecedor' } )
    aAdd( aDetVer, { '19','0022','01/06/2026', 'Adicionado confirmação do usuário no momento da geração da demanda de MPs para saber se usuário gostaria de gerar as OPs' } )
    aAdd( aDetVer, { '19','0023','02/06/2026', 'Correção de error-log ao tentar remover produto do ERP devido a utilização de variávels INCLUI e ALTERA em PEs antigos' } )
    aAdd( aDetVer, { '19','0024','02/06/2026', 'Correção de error-log devido a divergência na query principal de leitura quando utilizado em banco Oracle' } )
    aAdd( aDetVer, { '19','0025','03/06/2026', 'Permiti ao usuário editar tamanho das colunas e salvar preferências no seu perfil de usuário' } )
    aAdd( aDetVer, { '19','0026','08/06/2026', 'Correção de falha durante agendamento dos recálculos devido a variável não declarada aMPs' } )
    aAdd( aDetVer, { '19','0027','12/06/2026', 'Criação do ponto de entrada PEPNC10 para permitir ao cliente editar a condição de pagamento sugerida no momento da finalização do carrinho de compra' } )
    aAdd( aDetVer, { '19','0028','01/07/2026', 'Ordenação das colunas da grid de produtos x filial conforme a grid principal' } )
    aAdd( aDetVer, { '19','0029','01/07/2026', 'Enviar ao Supabase dados do último acesso para facilitar identificação da versão em uso e último acesso do cliente ao SmartSupply' } )
    aAdd( aDetVer, { '19','0030','02/07/2026', 'Novo sistema de notificação automática para SmartSupply' } )
    aAdd( aDetVer, { '20','0001','08/07/2026', 'Adição de parâmetro para que a empresa/filial possa definir se as movimentações de transferência entre filiais do mesmo grupo econômico devem ou não serem cosideradas para os cálculos de médias dos produtos' } )
    aAdd( aDetVer, { '20','0002','09/07/2026', 'Análise de demanda de MP avaliando estruturas à que a MP faz parte' } )
    aAdd( aDetVer, { '20','0003','09/07/2026', 'Melhorias nas rotinas de configuração interna para uso de estrutura própria de tabelas PNC_***' } )
    aAdd( aDetVer, { '20','0004','15/07/2026', 'Ajuste no contador de registros do tipo PA selecionados para produção.' } )
    aAdd( aDetVer, { '20','0005','15/07/2026', 'Remover chamada do processo de recálculo de todos os dados após a inserção do pedido/solicitação de compra' } )
    aAdd( aDetVer, { '20','0006','16/07/2026', 'Correção para que a tela de MPs do JSORDPRD utilize a mesma análise reversa de estruturas (NECREV) já usada pela grid principal, exibindo todos os componentes da estrutura independente de cadastro de fornecedor ou flag de MRP' } )
    aAdd( aDetVer, { '20','0007','17/07/2026', 'Tornado função de análise reversa padrão para execução via JOB/Schedule' } )
    aAdd( aDetVer, { '20','0008','20/07/2026', 'Adição da data e hora atualizada referente ao cálculo reverso no cabeçalho da grid de produtos' } )
    aAdd( aDetVer, { '21','0001','20/07/2026', 'Novo parâmetro de cálculo para permitir à empresa definir se o lead-time deve ser considerado no cálculo reverso de matéria-prima' } )
    aAdd( aDetVer, { '21','0002','22/07/2026', 'Melhorias visuais na exibição do roteiro de cálculo da sugestão' } )
    aAdd( aDetVer, { '21','0003','22/07/2026', 'Melhorias pontuais no algoritmo de cálculo da sugestão de compra/produção e adição de exportação de dados do roteiro de cálculo para relatório' } )
    aAdd( aDetVer, { '21','0004','22/07/2026', 'Ajuste para que a sequência de cálculo não carregue produtos de estrutura sem cadastro na SB1; aprimorado o fallback do lead-time do fornecedor (inclui média histórica) e separada a quantidade adicional por lead-time da demanda bruta das estruturas (novo campo DEMLDT), exibida individualmente na tela e na exportação' } )
    aAdd( aDetVer, { '21','0005','24/07/2026', 'Correção de bug que fazia com que houvesse inconsistências na exibição dos dados do carrinho de compras por fornecedor' } )
    aAdd( aDetVer, { '23','0001','04/08/2026', 'Novos recursos para o motor de cálculo de sugestão de compra multi-filial' } )
    aAdd( aDetVer, { '23','0002','11/08/2026', 'Ajuste do novo recurso de gráfico para adicionar casa decimal quando tipo de gráfico for "Misto" para que as barras fiquem coerentes com os números que são apresentados' } )
    aAdd( aDetVer, { '23','0003','19/08/2026', 'Checagens pontuais antes de usar alíases ligados a tabelas de controle interno' } )
    aAdd( aDetVer, { '23','0004','23/08/2026', 'Adição de novo campo "Mês Atual" na grid de quantidades por filial e ajuste do padrão de cálculo dos números apresentados nos gráficos' } )
    aAdd( aDetVer, { '23','0005','24/08/2026', 'Adição de critério para considerar/desconsiderar empresas do mesmo grupo econômico na listagem de produto x fornecedor conforme parâmetro interno se considera movimentação integrupo.' } )
    aAdd( aDetVer, { '23','0006','24/08/2026', 'Adição de critério para considerar/desconsiderar empresas do mesmo grupo econômico na listagem de histórico de entradas do produto' } )
    aAdd( aDetVer, { '23','0007','23/08/2026', 'Correção de falha "Falha na Abertura" no assistente de configuração ao aplicar ajustes na estrutura de tabelas internas, causada por conflito de acesso entre o Painel de Compras e o assistente ao usarem a mesma tabela simultaneamente' } )
    aAdd( aDetVer, { '23','0008','24/08/2026', 'Correção para que a sugestão de compra por filial no modo de cálculo Pool/Consolidado exiba corretamente quantidade zero para filiais sem consumo médio no período, em vez de uma fração residual do arredondamento' } )
    aAdd( aDetVer, { '23','0009','24/08/2026', 'Adição do código do produto no fornecedor na grid principal, sincronizado automaticamente ao trocar o fornecedor do produto (edição direta ou tela de seleção de fornecedores) e editável diretamente pelo usuário' } )
    aAdd( aDetVer, { '23','0010','24/08/2026', 'Adição dos campos de estoque mínimo e máximo editáveis na grid principal de produtos, com gravação direta no cadastro do produto, e adição do estoque mínimo/máximo por filial (via indicador de produto, quando cadastrado) na tela de quantidades por filial' } )
    aAdd( aDetVer, { '23','0011','24/08/2026', 'Adição de botão no carrinho de compras para remover um item da filial selecionada, substituindo a exclusão padrão da grid que não atualizava corretamente os dados internos nem desmarcava o produto na tela principal' } )
    aAdd( aDetVer, { '23','0012','24/08/2026', 'Melhoria de desempenho na tela do carrinho de compras, reduzindo o tempo de resposta ao editar itens em carrinhos com grande volume de produtos' } )
    aAdd( aDetVer, { '23','0013','04/09/2026', 'Ajuste da regra para alteração de preço de venda direto via grid principal, para que o sistema passe a coniderar também o ponto de entrada PEPNC06' } )
    aAdd( aDetVer, { '23','0014','16/09/2026', 'Otimização de performance no recálculo automático dos índices de produtos (JOB), reduzindo drasticamente o tempo de processamento em bases com grande volume de produtos ao passar a calcular giro, consumo e melhor fornecedor/preço em lote, ao invés de produto a produto' } )
    aAdd( aDetVer, { '23','0015','22/09/2026', 'Correção na análise de compras multi-filial para considerar corretamente a data do último recálculo de índices concluído em cada filial, evitando inconsistência no consumo médio quando a análise é iniciada enquanto o recálculo automático de alguma filial ainda está em andamento' } )
    aAdd( aDetVer, { '23','0016','30/09/2026', 'Correção para que o primeiro acesso ao painel em clientes novos leve direto ao cadastro das configurações internas, sem exigir o parâmetro de alias da antiga tabela de configurações' } )
    aAdd( aDetVer, { '23','0017','30/09/2026', 'Correção para permitir o uso do painel e do recálculo automático de índices sem a configuração da tabela de controle de produtos descontinuados (recurso temporariamente desativado) e para assumir o grupo padrão do produto quando o campo de agrupamento não estiver parametrizado' } )
    aAdd( aDetVer, { '23','0018','14/10/2026', 'Correção na ordenação da grid principal pelo clique no cabeçalho: passa a ordenar pela coluna clicada (e não pela coluna em foco), começa em ordem crescente, desempata pela descrição do produto e mantém a ordenação após filtros e recargas' } )
    aAdd( aDetVer, { '23','0019','14/10/2026', 'Estoque mínimo e máximo da grid principal e do cálculo passam a vir do indicador de produto da filial, quando cadastrado, e do cadastro geral do produto apenas na ausência do indicador; a alteração desses campos na grid grava no mesmo local de origem' } )
    aAdd( aDetVer, { '24','0001','16/10/2026', 'Novo filtro de produtos por IA: quando habilitado, a tela de filtro do painel permite descrever em texto livre quais produtos analisar e a IA converte a descrição em filtro, mantendo o cálculo normal da necessidade de compra' } )
    aAdd( aDetVer, { '25','0001','16/10/2026', 'Novo cadastro de rótulos de produtos, que substitui o antigo cadastro de tags: a mesma tela (Outras Ações ou F7) cria, edita, exclui e atribui rótulos coloridos ao produto, que aparecem como legendas em colunas ao lado da legenda de criticidade (quantidade definida por parâmetro), e a tela de filtro ganha a seleção dos rótulos a considerar' } )
    aAdd( aDetVer, { '25','0002','22/10/2026', 'Nova coluna com a data da última entrada de compra do produto na grid principal (data de digitação da nota mais recente do tipo normal, respeitando a configuração de transferências entre empresas do grupo) e correção de falha na tela de entradas do produto quando essas transferências são consideradas' } )
    aAdd( aDetVer, { '25','0003','29/10/2026', 'Nova coluna com a quantidade da última entrada de compra do produto na grid principal (soma das quantidades das notas de compra do tipo normal digitadas na data da última entrada, com os mesmos critérios da coluna de data; na análise com várias filiais, prevalece a data mais recente e, havendo empate, as quantidades são somadas)' } )
    aAdd( aDetVer, { '25','0004','30/10/2026', 'Correção da tela de rótulos do produto, que podia ficar parada em "Carregando..." em alguns ambientes com SQL Server: a lista de rótulos passa a ser montada junto com a tela, a consulta dos rótulos foi simplificada e qualquer falha passa a ser exibida na própria tela e registrada no log do servidor' } )
    aAdd( aDetVer, { '25','0005','30/10/2026', 'Correção da tela de rótulos do produto, que continuava parada em "Carregando..." quando aberta pelo SmartClient HTML (WebApp): a política de segurança do WebApp impedia a execução dos comandos embutidos na página, que passaram a ser carregados de um arquivo próprio publicado junto com a tela' } )
    aAdd( aDetVer, { '25','0006','30/10/2026', 'Correção na geração do pedido de compra pelo carrinho: quando a rotina padrão do Protheus indica falha mesmo tendo gravado o pedido (ex.: mensagem de interpretação de fórmula), o SmartSupply confere se o pedido foi gravado igual ao carrinho e, nesse caso, segue como pedido incluído (mensagem de sucesso, impressão, envio por e-mail e limpeza do carrinho), evitando que o usuário gere o mesmo pedido novamente' } )
    aAdd( aDetVer, { '26','0001','30/10/2026', 'Novo parâmetro interno para definir a entrega da compra multi-filial: distribuída (padrão, cada filial recebe a sua demanda) ou centralizada na filial corrente, que passa a receber no carrinho uma única linha por produto com a quantidade somada de todas as filiais selecionadas, com a quantidade sugerida editável direto na grid principal' } )
    aAdd( aDetVer, { '26','0002','30/10/2026', 'As filiais escolhidas para a análise de compra passam a ser guardadas nas preferências do usuário e vêm pré-selecionadas na próxima abertura do painel' } )
    aAdd( aDetVer, { '26','0003','30/10/2026', 'Correção na grid principal, que no cálculo individual por filial voltava a exibir a sugestão de compra já atendida logo após a geração do pedido ou da solicitação (ou após a exclusão de pedidos em aberto), e na replicação de valores no carrinho (Ctrl+R), que falhava nas colunas da segunda unidade de medida' } )
    aAdd( aDetVer, { '26','0004','30/10/2026', 'Correções no carrinho de compras: alterar o preço negociado ou o fornecedor de um produto que já está no carrinho não falha mais quando o produto não existe em alguma das filiais e recalcula o total de cada linha com a quantidade correta; incluir de novo um produto que já está no carrinho (ex.: pela tela de matérias-primas) soma na linha existente em vez de duplicá-la; e desmarcar o produto remove todas as suas linhas do carrinho, inclusive as de filiais retiradas da seleção' } )
    aAdd( aDetVer, { '26','0005','30/10/2026', 'Avisos para a entrega centralizada da compra multi-filial combinada com o cálculo individual por filial, que faz as demais filiais voltarem a sugerir a compra já pedida (risco de compra em dobro): ao carregar a análise, ao gerar o pedido ou a solicitação (com confirmação) e ao gravar os parâmetros internos' } )
    aAdd( aDetVer, { '26','0006','30/10/2026', 'Correção na troca do fornecedor dentro do carrinho de compras, que podia falhar nos ambientes sem o ponto de entrada de ajuste da condição de pagamento' } )
    aAdd( aDetVer, { '27','0001','02/11/2026', 'Novo cadastro de perfis de cálculo, único para a empresa e acessado em Outras Ações > Perfis de Cálculo, que substitui o cadastro antigo do dicionário de dados (os perfis existentes são migrados automaticamente no primeiro acesso, com as mesmas fórmulas): a fórmula da necessidade de compra é montada com as variáveis do cálculo, números, operadores e parênteses, com validação ao salvar; o perfil da análise passa a ser escolhido numa lista e a troca de perfil ou de fórmula recalcula a sugestão de cada filial' } )
    aAdd( aDetVer, { '27','0002','03/11/2026', 'Nova consulta (F3) do campo Perfil de Cálculo no cadastro de produtos, que lista os perfis do novo cadastro de perfis (ativos, com a fórmula em texto) num modal para seleção, no lugar da consulta do cadastro antigo' } )
    aAdd( aDetVer, { '27','0003','11/11/2026', 'Edição do estoque mínimo e do estoque máximo na grid principal com mais de uma filial selecionada: em vez de bloquear a alteração, o painel pergunta se ela vale para a filial atual ou para todas as filiais selecionadas e grava, em cada filial, no indicador de produto quando existir (senão no cadastro do produto), atualizando a coluna com a soma das filiais; quando a gravação também for alterar outras filiais (produto sem indicador na filial escolhida e cadastro do produto compartilhado), avisa quais filiais serão afetadas e pede confirmação' } )
    aAdd( aDetVer, { '27','0004','16/11/2026', 'Estoque mínimo e estoque máximo da grid principal com mais de uma filial selecionada: a coluna passa a somar o indicador de produto de cada filial que o possui e a contar o cadastro do produto uma única vez para as filiais sem indicador, também logo após a edição; o modo de cálculo Pool/Consolidado passa a usar esse mesmo estoque mínimo consolidado, em vez do mínimo da primeira filial' } )
    aAdd( aDetVer, { '27','0005','23/11/2026', 'Estoque mínimo e estoque máximo passam a respeitar o parâmetro padrão MV_ARQPROD: com SBZ, cada filial analisada usa o indicador de produto quando cadastrado (senão o cadastro do produto); com SB1, usa somente o cadastro do produto, sem consultar o indicador. Vale para o cálculo da sugestão de compra, a grid principal, a tela Quantidades x Filial, a análise reversa de estruturas e a edição na grid' } )
    aAdd( aDetVer, { '27','0006','23/11/2026', 'Correção para que, ao cancelar a alteração de estoque mínimo ou máximo na grid (na escolha das filiais ou no aviso de alteração em outras filiais), a célula volte ao valor anterior à edição e o cursor saia da célula, em vez de permanecer em edição' } )
    aAdd( aDetVer, { '27','0007','23/11/2026', 'Correção no combo de perfil de cálculo do painel, que exibia o código do perfil duas vezes (ex.: 01 - 01 - Consumo Histórico)' } )
    aAdd( aDetVer, { '28','0001','24/11/2026', 'Nova interface do painel de compras (cockpit em HTML, com a identidade visual da JS Soluções), escolhida pelo novo parâmetro de interface por filial: indicadores clicáveis, filtros e projeção numa barra só, grade com edição do cadastro do produto, detalhe do produto ao lado (gráfico de consumo, filiais, fornecedores, pedidos, movimentos, cálculo e rótulos), carrinhos sempre visíveis e fechamento do pedido numa gaveta, usando as mesmas regras de cálculo e gravação da interface clássica' } )
    aAdd( aDetVer, { '28','0002','24/11/2026', 'Ajustes na nova interface do painel: janela em tela cheia sem barra de título e sem rodapé, correção da grade que deixava de permitir edições depois de uma alteração, largura das colunas editável na configuração de colunas, índice de incidência exibido corretamente no detalhe do produto e botão de pesquisa padrão do Protheus nos campos que referenciam cadastros (condição de pagamento, transportadora, comprador, armazém, fornecedor, produto, grupo, tipo e unidade de medida)' } )
    aAdd( aDetVer, { '28','0003','24/11/2026', 'Correção do erro ao sair da nova interface do painel (por exemplo, escolhendo continuar o carrinho mais tarde): a janela fechava e em seguida o Protheus exibia a mensagem de erro de objeto inexistente' } )
    aAdd( aDetVer, { '28','0004','27/11/2026', 'Proteção ao limpar os filtros da análise na nova interface: o "Limpar tudo" abre a tela de filtro com os valores padrão em vez de pesquisar todos os produtos; cancelando a tela, a grade fica vazia sem pesquisa. O mesmo vale ao cancelar o filtro na abertura da rotina e ao remover um filtro que deixaria a faixa de produtos muito grande' } )
    aAdd( aDetVer, { '28','0005','27/11/2026', 'Campos customizados do carrinho de compras (pontos de entrada PEPNC01 e PEPNC02) exibidos e editáveis na nova interface, inclusive na replicação de colunas; correção da recarga do carrinho ao trocar de filial, que deixava esses campos vazios por não informar o cabeçalho ao PEPNC02' } )
    aAdd( aDetVer, { '28','0006','27/11/2026', 'Aviso de falha da nova interface com os detalhes técnicos (pilha de chamadas do erro), para agilizar o diagnóstico pelo suporte' } )
    aAdd( aDetVer, { '28','0007','02/12/2026', 'Pesquisa (lupa) dos campos da nova interface com alternativa própria do painel quando a consulta padrão do Protheus falha no ambiente, como ocorria na pesquisa de fornecedor da tela de filtro' } )

return aDetVer

/*/{Protheus.doc} JSCOLSIZ
Função para permitir ao usuário alterar e gravar no seu perfil o tamanho desejável para as colunas da grid de produtos
@type function
@version 12.1.2510
@author Visualize - Software e Inovação
@param aHeader, array, Header do browse de produtos
@param oPrefs, object, objeto contendo preferências do usuário para configuração do tamanho das colunas
@since 08/06/2026
@return object, oNewPrefs, objeto de preferências do usuário atualizado com os novos tamanhos re-definidos
/*/
user function JSCOLSIZ( aHeader, oPrefs )
    
    local oDlgSize as object
    local oMain    as object
    local aColumns := {} as array
    
    Private aAtual   := aClone( aHeader )
    Private oCampos  as object
    
    // Adiciona backup do título original (para detectar alteração em JSPREFSV) e coluna editável de tamanho
    aEval( aAtual, {|x| aAdd( x, x[01] ), aAdd( x, U_JSDEFSIZ( x[17], oPrefs )[1] ) } )

    aAdd( aColumns, FWBrwColumn():New() )
	aColumns[len(aColumns)]:SetTitle( 'Campo' )
	aColumns[len(aColumns)]:SetSize( 8 )
	aColumns[len(aColumns)]:SetType( 'C' )
	aColumns[len(aColumns)]:SetPicture( '@!' )
	aColumns[len(aColumns)]:SetData( {|| aAtual[oCampos:nAt][17] } )
	
	aAdd( aColumns, FWBrwColumn():New() )
	aColumns[len(aColumns)]:SetTitle( 'Título' )
	aColumns[len(aColumns)]:SetSize( 15 )
	aColumns[len(aColumns)]:SetType( 'C' )
	aColumns[len(aColumns)]:SetPicture( '@x' )
	aColumns[len(aColumns)]:SetData( {|| aAtual[oCampos:nAt][01] } )
    aColumns[len(aColumns)]:SetEdit(.T.)
    aColumns[len(aColumns)]:SetReadVar( 'aAtual[oCampos:nAt][01]' )

    aAdd( aColumns, FWBrwColumn():New() )
	aColumns[len(aColumns)]:SetTitle( 'Tamanho' )
	aColumns[len(aColumns)]:SetSize( 5 )
	aColumns[len(aColumns)]:SetType( 'N' )
	aColumns[len(aColumns)]:SetPicture( '@E 999' )
    aColumns[len(aColumns)]:SetAlign( 0 )
	aColumns[len(aColumns)]:SetData( {|| aAtual[oCampos:nAt][len(aAtual[oCampos:nAt])] } )
    aColumns[len(aColumns)]:SetEdit(.T.)
    aColumns[len(aColumns)]:SetReadVar( 'aAtual[oCampos:nAt][len(aAtual[oCampos:nAt])]' )

    oDlgSize := FWDialogModal():New()
    oDlgSize:SetEscClose( .T. )
    oDlgSize:SetTitle( "Tamanho das Colunas" )
    oDlgSize:SetSize( 310, 200 )
    oDlgSize:SetSubTitle( "Permite que o usuário defina o tamanho desejado para cada coluna da grid de produtos" )
    oDlgSize:CreateDialog()
	oDlgSize:AddCloseButton( {|| oDlgSize:DeActivate()}, "Cancelar" )
	oDlgSize:AddOkButton( {|| oPrefs := U_JSPREFSV( aAtual, oPrefs ), oDlgSize:DeActivate() }, "Ok" )

    oMain := oDlgSize:GetPanelMain()

    oCampos := FWBrowse():New( oMain )
	oCampos:SetDataArray()
	oCampos:SetArray( aAtual )
	oCampos:DisableConfig()
	oCampos:DisableReport()
	oCampos:SetLineHeight(20)
	oCampos:SetColumns( aColumns )
    oCampos:SetEditCell(.T., {|| .T.})
	oCampos:Activate()

    oDlgSize:Activate()
    
return oPrefs

/*/{Protheus.doc} JSDEFSIZ
Função para definição default do tamanho dos campos da grid de produtos
@type function
@version 12.1.2510
@author Visualize - Software e Inovação
@since 08/06/2026
@param cField, character, ID do campo
@return array, aReturn[nSize, nDecimal, lCanChange]
/*/
user function JSDEFSIZ( cField, oPrefs )
    
    local nSize      := 0 as numeric
    local nDecimal   := 0 as numeric
    local lCanChange := .T. as logical
    local aFields    := {}
    
    aFields := {{ "QTDBLOQ" , 11, 0 },;
                { "NECCOMP" , 11, 0 },;
                { "ORIGCALC", 08, 0, .F. /* lCanChange */ },;
                { "QTDSOL"  , 11, 0 },;
                { "PRCNEGOC", 11, 2 },;
                { "ULTPRECO", 11, 2 },;
                { "PRCVEN"  , 11, 2 },;
                { "CONSMED" , 14, 4 },;
                { "DURACAO" , 03, 0 },;
                { "DURAPRV" , 03, 0 },;
                { "ORDPROD" , GETSX3CACHE('C2_QUANT', 'X3_TAMANHO'), GETSX3CACHE('C2_QUANT', 'X3_DECIMAL') },;
                { "ESTOQUE" , GetSX3Cache("B2_QATU", "X3_TAMANHO"), GetSX3Cache("B2_QATU", "X3_DECIMAL") },;
                { "EMPENHO" , GetSX3Cache("B2_RESERVA", "X3_TAMANHO"), GetSX3Cache("B2_RESERVA", "X3_DECIMAL") },;
                { "QTDCOMP" , GetSX3Cache("C7_QUANT", "X3_TAMANHO"), GetSX3Cache("C7_QUANT", "X3_DECIMAL") },;
                { "LEADTIME", GetSX3Cache("B1_PE", "X3_TAMANHO"), GetSX3Cache("B1_PE", "X3_DECIMAL") },;
                { "TPLDTIME", 01, 0, .F. /* lCanChange */ },;
                { "PREVENT" , 08, 0 },;
                { "ULTENT"  , 08, 0 },;
                { "QTDULT"  , GetSX3Cache("D1_QUANT", "X3_TAMANHO"), GetSX3Cache("D1_QUANT", "X3_DECIMAL") } }

    if ValType(oPrefs) == 'J' .and. oPrefs:hasProperty( cField )
        // Se o campo estiver com conteúdo definido nas preferências do usuário, prevalece a configuração do usuário
        nSize      := oPrefs[cField]
        if aScan( aFields, {|x| AllTrim(x[1]) == AllTrim(cField) } ) > 0
            nDecimal   := aFields[aScan( aFields, {|x| AllTrim(x[1]) == AllTrim(cField) } )][3]
        else
            nDecimal   := GetSX3Cache( cField, "X3_DECIMAL" )
        endif
        lCanChange := .T.
    elseif aScan( aFields, {|x| AllTrim(x[1]) == AllTrim(cField) } ) > 0
        // Retorna tamanho dos campos virtuais criados apenas na interface do usuário
        nSize      := aFields[aScan( aFields, {|x| AllTrim(x[1]) == AllTrim(cField) } )][2]
        nDecimal   := aFields[aScan( aFields, {|x| AllTrim(x[1]) == AllTrim(cField) } )][3]
        // Permite ao usuário editar o campo quando não for informado o campo de restrição ou quando o campo de restrição estiver como True (lCanChange)
        lCanChange := len(aFields[aScan( aFields, {|x| AllTrim(x[1]) == AllTrim(cField) } )]) == 3 .or. aFields[aScan( aFields, {|x| AllTrim(x[1]) == AllTrim(cField) } )][4]
    else    
        // Busca do SX3
        nSize      := GetSX3Cache( cField, "X3_TAMANHO" )
        nDecimal   := GetSX3Cache( cField, "X3_DECIMAL" )
        lCanChange := .T.
    endif

return { nSize, nDecimal, lCanChange }

/*/{Protheus.doc} JSDEFTIT
Função para definição do título de exibição de um campo da grid de produtos, permitindo que o
usuário substitua o título padrão por um mais curto (personalização gravada nas preferências)
@type function
@version 12.1.2510
@author Visualize - Software e Inovação
@since 08/06/2026
@param cField, character, ID do campo
@param cTitulo, character, título padrão do campo
@param oPrefs, object, objeto contendo preferências do usuário
@return character, cTitulo
/*/
user function JSDEFTIT( cField, cTitulo, oPrefs )
    local cRet := cTitulo as character
    if ValType( oPrefs ) == 'J' .and. oPrefs:hasProperty( cField +"_TIT" )
        cRet := oPrefs[ cField +"_TIT" ]
    endif
return cRet

/*/{Protheus.doc} JSSUPSM0
Função para obter as filiais da empresa que o usuário estiver conectado
@type functionq
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 11/10/2024
@return array, aFilData
/*/
user function JSSUPSM0()
	
	local aFilData := {} as array
	local cQuery   := "" as character

	cQuery := "SELECT DISTINCT A2.A2_COD FROM SYS_COMPANY M0 "
	
	cQuery += "INNER JOIN "+ RetSqlName( 'SA2' ) +" A2 "
	cQuery += " ON A2.A2_FILIAL  = '"+ FWxFilial( 'SA2' ) +"' " 
	cQuery += "AND A2.A2_CGC     = M0.M0_CGC "
	cQuery += "AND A2.D_E_L_E_T_ = ' ' "

	cQuery += "WHERE M0.D_E_L_E_T_  = ' ' "
	DBUseArea( .T., "TOPCONN", TcGenQry(,,cQuery), 'SM0TMP', .F., .T.)	
	while ! SM0TMP->(EOF())
		aAdd( aFilData, SM0TMP->A2_COD )
		SM0TMP->( DBSkip() )
	end
	SM0TMP->( DBCloseArea() )
		
return aFilData

/*/{Protheus.doc} JSWFSOL
Função para criação automática da estrutura do workflow para disparo automático de e-mail ao comprador
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 5/5/2025
@return logical, lSuccess
/*/
user function JSWFSOL()

    local lSuccess := .T. as logical
	local oFile    as object
	local cPath    := "/workflow/"
	local cFileWF  := "painel_compras_solicitacao_v01.html"
	local cWF      := "" as character

	lSuccess := File( cPath + cFileWF )
	if ! lSuccess
		cWF := solicWF()
		oFile := FWFileWriter():New( cPath + cFileWF )
		if oFile:Create()
			oFile:Write( cWF )
			oFile:Close()
		endif
        lSuccess := File( cPath + cFileWF )
	endif

return { lSuccess, iif( lSuccess, cPath + cFileWF, "" ) }

/*/{Protheus.doc} solicWF
Workflow de nova solicitação 
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 5/5/2025
@return character, cWF
/*/
static function solicWF()
    
    local cWF := "" as character

    cWF := "<!DOCTYPE html>" + CEOL
    cWF += " <html>" + CEOL

    cWF += "	<head>" + CEOL
    cWF += '		<meta http-equiv="Content-Language" content="en-us">' + CEOL
    cWF += '		<meta http-equiv="Content-Type" content="text/html; charset=windows-1252">' + CEOL
    cWF += '		<title>Workflow %EMPRESA%</title>' + CEOL
    cWF += '	</head>' + CEOL
    cWF += '	<body style="font-family: Arial, Tahoma, Calibri, sans-serif; font-size:14px; font-weight: normal; " >' + CEOL
    cWF += '		<p style="color: #ff8000; font-weight: bold">%TITULOMSG%</p>' + CEOL
    cWF += '		<p> ' + CEOL
    cWF += '			<b> A T E N Ç Ã O </b>, ' + CEOL
    cWF += '		</p>' + CEOL

    cWF += '		<p style="text-align: justify" >Solicitação de compra ' + CEOL
    cWF += '			<b> %SOLICITACAO%</b> gerada pelo usuário ' + CEOL
    cWF += '			<b> %USUARIO%</b> em ' + CEOL
    cWF += ' 			<b> %DATAHORA%</b> ' + CEOL
    cWF += '			. Abaixo estão listados os produtos solicitados, são eles: ' + CEOL
    cWF += '		</p>' + CEOL

    cWF += '		<table style="width:100%; border-collapse: collapse">' + CEOL
    cWF += '			<tr>' + CEOL
    cWF += '				<td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); color:white; border-top-left-radius: 5px;" align="center"> Produto </td>' + CEOL
    cWF += '				<td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); color:white; " align="center"> Descrição </td>' + CEOL
    cWF += '				<td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); color:white; " align="center"> Un.Med. </td>' + CEOL
    cWF += '				<td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); color:white; " align="center"> Nec. Compra </td>' + CEOL
    cWF += '			</tr>' + CEOL
    cWF += '		<tr>' + CEOL
    cWF += '				<td style="border-left: 1px solid rgb(204, 109, 20); background-color: %it.clproduto%" align="left">' + CEOL
    cWF += '					<font size="2">%IT.PRODUTO% </font></td>' + CEOL
    cWF += '				<td style="border-collapse: collapse; border-spacing: 5px; padding: 10px; background-color: %it.cldescricao%" align="left">' + CEOL
    cWF += '					<font size="2">%IT.DESCRICAO% </font></td>' + CEOL
    cWF += '				<td style="border-collapse: collapse; border-spacing: 5px; padding: 10px; background-color: %it.clunimed%" align="center">' + CEOL
    cWF += '					<font size="2">%IT.UNIMED% </font></td>' + CEOL
    cWF += '				<td style="border-collapse: collapse; border-spacing: 5px; padding: 10px; background-color: %it.clnecessidade%" align="right">' + CEOL
    cWF += '					<font size="2">%IT.NECESSIDADE% </font></td>' + CEOL
    cWF += '			</tr>' + CEOL
    cWF += '			<tr>' + CEOL
    cWF += '				 <td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); border-bottom-left-radius: 5px; " ></td>' + CEOL
    cWF += '				 <td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); color: white"></td>' + CEOL
    cWF += '				 <td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); color: white"></td>' + CEOL
    cWF += '				 <td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); border-bottom-right-radius: 5px; color: white" align="right" ></td>' + CEOL
    cWF += '			</tr>' + CEOL
    cWF += '		</table>' + CEOL
    cWF += '		</br>' + CEOL

    cWF += '		<span style="font-family:  Tahoma, Calibri, sans-serif; color:#FF8000;"><font size="1">' + CEOL
    cWF += '			</br>' + CEOL
    cWF += '			<hr noshade color="#FF8000" size="0.5px">' + CEOL
    cWF += '				<p align="left">' + CEOL
    cWF += '					<b>Esta mensagem foi enviada de maneira automática pelos nossos sitemas, portanto, não há necessidade de resposta.</b>' + CEOL
    cWF += '				</p>' + CEOL
    cWF += ' 			</hr>' + CEOL

    cWF += '		</span>' + CEOL
    cWF += '	</body>' + CEOL
    cWF += '</html>'  + CEOL

return cWF

/*/{Protheus.doc} JSFILIAL
Função para retornar expressão de filial conforme configurações de cada tabela.
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 07/10/2024
@param cAlias, character, alias da tabela que se deseja executar um filtro de filial
@param aFil, array, vetor com filiais que se deseja filtrar
@return character, cFilExp
/*/
user function JSFILIAL( cAlias, aFil )
    
    local cFilExp := "" as character
    local aUsed   := {} as array
    local nSize   := Len( AllTrim( FWxFilial( cAlias ) ) )
    local nFil    := 0 as numeric
    local cAux    := "" as character
    local cField  := iif( SubStr( cAlias, 01, 01 ) == 'S', SubStr( cAlias, 02,02 ) +'_FILIAL', cAlias +'_FILIAL' )
    local nAux    := 0 as numeric

    if nSize > 0 

        // Repassa todas as filiais selecionadas pelo usuário e monta um subvetor com as filiais já compatibilizadas com o tamanho utilizado pela tabela
        for nFil := 1 to len(aFil)
            cAux := SubStr( aFil[nFil], 01, nSize )
            if aScan( aUsed, {|x| AllTrim(x) == AllTrim(cAux) } ) == 0
                aAdd( aUsed, PADR(cAux, TAMSX3( cField )[1], ' ' ) )
            endif
        next nFil
       
        // Monta expressão IN para uso na query
        if len( aUsed ) == 0
            cFilExp := " = '"+ Replicate( 'Z', TAMSX3( cField )[1] ) +"' "
        elseif len( aUsed ) == 1        // Se foi selecionado apenas uma filial, muda a expressão da query para dar mais performance
            cFilExp := " = '"+ aUsed[1] +"' "
        else
            cFilExp := " IN ( "
            aEval( aUsed, {|x| nAux++, cFilExp += "'"+ x +"'" + iif( nAux < len( aUsed ), ',', '' ) } )        
            cFilExp += " ) "
        endif

    elseif nSize == 0 .and. len( aFil ) > 0                 // Se existir filial selecionada e o tamanho do campo for zero
        cFilExp := " = '"+ FWxFilial( cAlias ) +"' "

    elseif nSize == 0 .and. len( aFil ) == 0                // Erra o filtro propositalmente para fazer com que o banco não retorne nenhum registro.
        cFilExp := " <> '"+ FWxFilial( cAlias ) +"'  "  
    endif

return cFilExp

/*/{Protheus.doc} JSPAITYP
Função da consulta padrão PAITYP para retornar tipos de produtos desejados.
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 11/8/2024
@param cTipos, character, tipos de produtos que estão filtrados
@return character, _cTypes
/*/
user function JSPAITYP( cTipos )
    
    local oDlgType as object
    local oMain    as object
    local oTipos   as object
    local aTipos   := {} as array
    local aColumns := {} as array
    local lMark    := .F. as logical
    local aTypes   := {} as array
    local cRet  := "" as character

    aTypes := StrTokArr( AllTrim(cTipos), "/" )

    DBSelectArea( 'SX5' )
	SX5->( DBSetOrder(1) )
		if DBSeek( FWxFilial( 'SX5' ) + '02'  )
		while ! SX5->( EOF() ) .and. SX5->X5_FILIAL == FWxFilial( 'SX5' ) .AND. SX5->X5_TABELA == '02'
			aAdd( aTipos, { aScan( aTypes, {|x| AllTrim(x) == AllTrim( SX5->X5_CHAVE ) } ) > 0,;
							AllTrim( SX5->X5_CHAVE ),;
							AllTrim( SX5->X5_DESCRI ) } )
			SX5->( DBSkip() )
		end
	endif

    aAdd( aColumns, FWBrwColumn():New() )
	aColumns[len(aColumns)]:SetTitle( 'Tipo' )
	aColumns[len(aColumns)]:SetSize( 2 )
	aColumns[len(aColumns)]:SetType( 'C' )
	aColumns[len(aColumns)]:SetPicture( '@!' )
	aColumns[len(aColumns)]:SetData( {|| aTipos[oTipos:nAt][2] } )
	
	aAdd( aColumns, FWBrwColumn():New() )
	aColumns[len(aColumns)]:SetTitle( 'Descrição' )
	aColumns[len(aColumns)]:SetSize( 30 )
	aColumns[len(aColumns)]:SetType( 'C' )
	aColumns[len(aColumns)]:SetPicture( '@x' )
	aColumns[len(aColumns)]:SetData( {|| aTipos[oTipos:nAt][3] } )

    oDlgType := FWDialogModal():New()
    oDlgType:SetEscClose( .T. )
    oDlgType:SetTitle( "Tipos de Produtos" )
    oDlgType:SetSize( 310, 200 )
    oDlgType:SetSubTitle( "Selecione um ou mais tipos de produtos para análise..." )
    oDlgType:CreateDialog()
	oDlgType:AddCloseButton( {|| oDlgType:DeActivate()}, "Cancelar" )
	oDlgType:AddOkButton( {|| cRet := "",; 
                             aEval( aTipos, {|x| iif( x[1], cRet += iif( Empty(cRet),"","/" )+ x[2], Nil ) } ),;
                              oDlgType:DeActivate() }, "Ok" )

    oMain := oDlgType:GetPanelMain()

    oTipos := FWBrowse():New( oMain )
	oTipos:SetDataArray()
	oTipos:SetArray( aTipos )
	oTipos:DisableConfig()
	oTipos:DisableReport()
	oTipos:SetLineHeight(20)
	oTipos:AddMarkColumns( {|oTipos| if( aTipos[oTipos:nAt][1], 'LBOK','LBNO' ) },;
							{|oTipos| aTipos[oTipos:nAt][1] := !aTipos[oTipos:nAt][1] },;
							{|oTipos| lMark := !aTipos[1][1], aEval( aTipos, {|x| x[1] := lMark } ), oTipos:UpdateBrowse() } )
	oTipos:SetColumns( aColumns )
	oTipos:Activate()

    oDlgType:Activate()
    
    cRet := PADR( cRet, 200, ' ' )

return cRet

/*/{Protheus.doc} JSUSASBZ
Indica se a filial corrente (cFilAnt) usa o indicador de produto (SBZ) para o estoque mínimo/máximo, conforme o
parâmetro padrão MV_ARQPROD: com 'SBZ', vale o indicador da filial quando houver registro do produto (senão, o
cadastro do produto - SB1); com 'SB1' (padrão do parâmetro), somente o cadastro do produto, sem consultar a SBZ.
Exige a tabela SBZ no dicionário de dados com os campos BZ_EMIN e BZ_EMAX. O resultado fica guardado por empresa e
filial durante a execução, para não ler o parâmetro a cada produto
@type function
@version 27.0005
@author Jean Carlos Pandolfo Saggin
@since 23/11/2026
@return logical, lUsaSBZ - .T. quando a filial corrente usa o indicador de produto (SBZ)
/*/
user function JSUSASBZ()

    local lUsaSBZ := .F. as logical
    local cChvFil := cEmpAnt + cFilAnt as character

    if ValType( hArqPrd ) != 'O'
        hArqPrd := HMNew()
    endif
    if ! HMGet( hArqPrd, cChvFil, @lUsaSBZ )
        lUsaSBZ := Upper( AllTrim( SuperGetMv( 'MV_ARQPROD', .F., 'SB1' ) ) ) == 'SBZ'
        if lUsaSBZ .and. FWAliasInDic( 'SBZ' )
            DBSelectArea( 'SBZ' )
            lUsaSBZ := SBZ->( FieldPos( 'BZ_EMIN' ) ) > 0 .and. SBZ->( FieldPos( 'BZ_EMAX' ) ) > 0
        else
            lUsaSBZ := .F.
        endif
        HMSet( hArqPrd, cChvFil, lUsaSBZ )
    endif

return lUsaSBZ

/*/{Protheus.doc} JSQRYINF
Função para montagem de query de análise do MRP para Painel de Compras
@type function
@version 20.0006
@author Jean Carlos Pandolfo Saggin
@since 11/21/2024
@param aConf, array, vetor de configurações do painel
@param aFilters, array, vetor de filtros aplicados na pesquisa dos produtos a serem calculados
@param cPedSol, character, Indica o tipo de pedido que vai ser gerado 1-Pedido ou 2-Solicitacao
@param aCustom, array, campos customizados pelo cliente
@param aMPs, array, array contendo os itens específicos que estão sendo analisados (MPs)
Obs.: a partir da versão 20.0006, quando aMPs vem preenchido (consulta de MPs específicas,
tela JSORDPRD): (1) o JOIN com a análise reversa de estruturas (PNC_RVCALC) também é avaliado,
para usar a mesma sugestão materializada (NECREV/ISCOMP) já usada pela grid principal; (2) o
JOIN com fornecedor (SA5/SA2) passa a ser LEFT JOIN, e o filtro B1_MRP='S' deixa de ser aplicado,
para que todo componente da estrutura seja exibido, mesmo sem fornecedor cadastrado ou sem a
flag de MRP habilitada.
@param cAIWhere, character, expressão de filtro gerada pela IA e validada por U_JSAIVLD (opcional). Quando
informada, é aplicada somente sobre as colunas da tabela derivada TEMP (query externa) e a query interna passa
a devolver as colunas descritivas GRUPO, GRPTAB (quando existir B1_XGPTP), FORNOME e FORFANT
@param aFilRot, array, filtro por rótulos dos produtos { lTodos, aIDs, lSemRotulo } (opcional). Com lTodos = .F.,
mantém apenas os produtos com algum dos rótulos de aIDs e, se lSemRotulo, também os produtos sem rótulo
@return character, cQuery
/*/
user function JSQRYINF( aConf, aFilters, cPedSol, aCustom, aMPs, cAIWhere, aFilRot )
    
    Local cTmp     := ""
	Local aTmp     := {}
    local cQuery   := "" as character
    local cZB3     := "PNC_PROD_"+ cEmpAnt // Nome fixo da tabela de índices por produto (fora do dicionário)
    local nX       := 0  as numeric
    local cLocais  := "" as character
    local cTypes   := "" as character
    local aAux     := {} as array
    local y        := 0  as numeric
    local lLike    := .F. as logical
    local cFilHist := cFilAnt
    local nFil     := 0 as numeric
    local cDB      := TCGetDB()
    local cFdGroup := AllTrim( SuperGetMv( 'MV_X_PNC13',,'B1_GRUPO' ) )
    local cMPs     := "" as character
    local lRevFil  := .F. as logical
    local dDtCalc  := StoD("") as date
    local lModoIA  := .F. as logical
    local lRotFil  := .F. as logical
    local lRotSem  := .F. as logical
    local cRotIds  := "" as character
    local cRotCond := "" as character

    default aConf    := U_JSGETCFG( .T. /* lAuto */)
    default aFilters := {}
    default cPedSol  := '1'
    default aCustom  := {}
    default aMPs     := {} 
    default cAIWhere := ""
    default aFilRot  := {}

    // Filtro por IA não se aplica à consulta de MPs específicas. A expressão é revalidada aqui (defesa em
    // profundidade): se, por qualquer motivo, chegar uma expressão fora da lista permitida, nada é devolvido
    lModoIA := len( aMPs ) == 0 .and. ! Empty( cAIWhere )
    if lModoIA .and. ! U_JSAIVLD( cAIWhere )
        FWLogMsg( 'WARN', /*cTransactionId*/, 'SMARTSUPPLY', 'JSQRYINF', '', '02', 'Expressão de filtro por IA rejeitada na revalidação: '+ cAIWhere )
        cAIWhere := "0=1"
    endif

    // Filtro por rótulos (aFilRot = { lTodos, aIDs, lSemRotulo }): só quando o usuário desmarcou algum rótulo.
    // Os IDs são numéricos (convertidos com Int), nunca texto livre do usuário
    lRotFil := len( aMPs ) == 0 .and. ValType( aFilRot ) == 'A' .and. len( aFilRot ) >= 3 .and.;
               ValType( aFilRot[1] ) == 'L' .and. ! aFilRot[1] .and. ValType( aFilRot[2] ) == 'A' .and.;
               TCCanOpen( "PNC_LABEL_"+ cEmpAnt ) .and. TCCanOpen( "PNC_LABEL_PROD_"+ cEmpAnt )
    if lRotFil
        lRotSem := ValType( aFilRot[3] ) == 'L' .and. aFilRot[3]
        for nX := 1 to len( aFilRot[2] )
            if ValType( aFilRot[2][nX] ) == 'N'
                if ! Empty( cRotIds )
                    cRotIds += ","
                endif
                cRotIds += cValToChar( Int( aFilRot[2][nX] ) )
            endif
        next nX
    endif

    lLike := iif( len( aMPs ) == 0, At( '*', aFilters[5] ) > 0, .F. )
    
    // Quando não vier parâmetros, retorna query vazia
    if !len( aConf ) > 0 .and. !len( aFilters ) > 0
        return cQuery
    endif

    // Quando as MPs vierem preenchidas, monta uma string para informar os códigos na query de leitura dos dados
    if len( aMPs ) > 0
        aEval( aMPs, {|x| cMPs += iif( !Empty( cMPs ), ',', '' ) +"'"+ x[1] +"'" } )
    else
        cTmp := Upper( AllTrim( aFilters[1] ) )
        aTmp := StrTokArr( cTmp, ' ' )
        aAux := StrTokArr(AllTrim(aFilters[2]),'/')
        // Cria expressão para a query SQL
        aEval( aAux, {|x| y++, cTypes += "'"+ x +"'" + iif( y < len( aAux ),',','' ) } )
    endif

    // Monta string referente aos armazens que serão utilizados para somatório dos saldos dos produtos
	aAux    := StrTokArr( AllTrim( aConf[16] ), '/' )
	cLocais := ""
	For nX := 1 to Len( aAux )
		cLocais += PADR( AllTrim( aAux[nX] ), TAMSX3('B2_LOCAL')[01], ' ') + iif( nX == Len(aAux),'',"','" )
	Next nX
    // Valida existência de conteúdo no parâmetro de armazéns
	if Empty( cLocais )
		Hlp( 'SEMLOCAIS',; 
             'Locais de estoque a serem considerados não definidos nos parâmetros do Painel de Compras!',;
             'Defina os armazéns para leitura de saldo em estoque e tente novamente!' )
        Return cQuery 
	EndIf
    
    cQuery := "SELECT TEMP.* FROM ( "+ CEOL
    for nFil := 1 to len( _aFil )
        cFilAnt := _aFil[nFil]

        // Data do ultimo recalculo CONCLUIDO com sucesso para ESTA filial (MV_X_PNC12 so e atualizado
        // por GMINDPRO ao terminar o processamento completo da filial) - evita tanto usar uma unica
        // data para todas as filiais (bug antigo, quando dDtCalc era lido 1x fora do loop) quanto
        // considerar um recalculo em andamento e ainda incompleto como se fosse o mais recente (bug
        // do MAX(DTREF) anterior, quando o usuario roda a analise enquanto o JOB de outra filial
        // ainda esta processando)
        dDtCalc := CtoD( SubStr( GetMv( 'MV_X_PNC12',,DtoC(Date()) ), 01, 10 ) )

        // Indica se a filial utiliza a análise reversa de estruturas (resultado materializado pelo U_JSREVEST)
        lRevFil := ! isInCallStack( 'U_GMINDPRO' ) .and. U_JSANAREV( cFilAnt ) .and. TCCanOpen( "PNC_RVCALC_"+ cEmpAnt )

        cQuery += "SELECT '"+ cFilAnt +"' FILIAL, B1.B1_COD, B1.B1_DESC, B1.B1_TIPO, B1.B1_UM, B1.B1_LM, B1.B1_QE, B1.B1_LE, "
        if len( aMPs ) > 0 .or. ! Empty( aFilters[3] )
            cQuery += "COALESCE(" +iif( aConf[22] == '1', "B1.B1_PROC", "A5.A5_FORNECE") +",'"+ Space( TAMSX3('A5_FORNECE')[1] ) +"') AS A5_FORNECE, " + CEOL
            cQuery += "COALESCE("+ iif( aConf[22] == '1', "B1.B1_LOJPROC", "A5.A5_LOJA") +",'"+ Space( TAMSX3('A5_LOJA')[1] ) +"') AS A5_LOJA, " + CEOL
        else
            cQuery += "'"+ Space( TAMSX3('A5_FORNECE')[1] ) +"' A5_FORNECE, "+ CEOL
            cQuery += "'"+ Space( TAMSX3('A5_LOJA')[1] ) +"' AS A5_LOJA, " + CEOL
        endif
        cQuery += "B1.R_E_C_N_O_ RECSB1, " + CEOL

        // Colunas descritivas usadas apenas pelo filtro por IA (U_JSAIFLT), para que a expressão gerada possa
        // filtrar por grupo, grupo de tabela de preço e nome/fantasia do fornecedor padrão do produto
        if lModoIA
            cQuery += "B1."+ cFdGroup +" GRUPO, " + CEOL
            if SB1->( FieldPos( 'B1_XGPTP' ) ) > 0
                cQuery += "B1.B1_XGPTP GRPTAB, " + CEOL
            endif
            cQuery += "COALESCE((SELECT MAX(A2N.A2_NOME) FROM "+ RetSqlName( 'SA2' ) +" A2N " + CEOL
            cQuery += "WHERE A2N.A2_FILIAL  = '"+ FWxFilial( 'SA2' ) +"' " + CEOL
            cQuery += "  AND A2N.A2_COD     = B1.B1_PROC " + CEOL
            cQuery += "  AND A2N.A2_LOJA    = B1.B1_LOJPROC " + CEOL
            cQuery += "  AND A2N.D_E_L_E_T_ = ' ' ),' ') FORNOME, " + CEOL
            cQuery += "COALESCE((SELECT MAX(A2F.A2_NREDUZ) FROM "+ RetSqlName( 'SA2' ) +" A2F " + CEOL
            cQuery += "WHERE A2F.A2_FILIAL  = '"+ FWxFilial( 'SA2' ) +"' " + CEOL
            cQuery += "  AND A2F.A2_COD     = B1.B1_PROC " + CEOL
            cQuery += "  AND A2F.A2_LOJA    = B1.B1_LOJPROC " + CEOL
            cQuery += "  AND A2F.D_E_L_E_T_ = ' ' ),' ') FORFANT, " + CEOL
        endif

        cQuery += "COALESCE((SELECT SUM(B2.B2_QATU) FROM "+ RetSqlName( 'SB2' ) +" B2 " + CEOL
        cQuery += "WHERE B2.B2_FILIAL = '"+ FWxFilial( 'SB2' ) +"' " + CEOL
        cQuery += "  AND B2.B2_COD    = B1.B1_COD "+ CEOL
        cQuery += "  AND B2.B2_LOCAL  IN ( '"+ cLocais +"' ) " + CEOL
        cQuery += "  AND B2.D_E_L_E_T_ = ' ' ),0) ESTOQUE, " + CEOL

        cQuery += "COALESCE((SELECT SUM(B2.B2_RESERVA+B2.B2_QEMP) FROM "+ RetSqlName( 'SB2' ) +" B2 " + CEOL
        cQuery += "WHERE B2.B2_FILIAL = '"+ FWxFilial( 'SB2' ) +"' " + CEOL
        cQuery += "  AND B2.B2_COD    = B1.B1_COD "+ CEOL
        cQuery += "  AND B2.B2_LOCAL  IN ( '"+ cLocais +"' ) " + CEOL
        cQuery += "  AND B2.D_E_L_E_T_ = ' ' ),0) EMPENHO, " + CEOL
        cQuery += "B1.B1_PE, " + CEOL
        // Estoque mínimo/máximo da filial analisada, conforme o parâmetro MV_ARQPROD (U_JSUSASBZ): com SBZ, o indicador
        // de produto da filial quando cadastrado, senão o cadastro do produto (SB1); com SB1, somente o cadastro do
        // produto - mesma regra de getMinMax (GMPAICOM). Mantém os nomes B1_EMIN/B1_EMAX para os consumidores
        if U_JSUSASBZ()
            cQuery += "COALESCE((SELECT BZ.BZ_EMIN FROM "+ RetSqlName( 'SBZ' ) +" BZ " + CEOL
            cQuery += "WHERE BZ.BZ_FILIAL  = '"+ FWxFilial( 'SBZ' ) +"' " + CEOL
            cQuery += "  AND BZ.BZ_COD     = B1.B1_COD " + CEOL
            cQuery += "  AND BZ.D_E_L_E_T_ = ' ' ), B1.B1_EMIN) B1_EMIN, " + CEOL
            cQuery += "COALESCE((SELECT BZ.BZ_EMAX FROM "+ RetSqlName( 'SBZ' ) +" BZ " + CEOL
            cQuery += "WHERE BZ.BZ_FILIAL  = '"+ FWxFilial( 'SBZ' ) +"' " + CEOL
            cQuery += "  AND BZ.BZ_COD     = B1.B1_COD " + CEOL
            cQuery += "  AND BZ.D_E_L_E_T_ = ' ' ), B1.B1_EMAX) B1_EMAX, " + CEOL
        else
            cQuery += "B1.B1_EMIN B1_EMIN, " + CEOL
            cQuery += "B1.B1_EMAX B1_EMAX, " + CEOL
        endif
        
        cQuery += "COALESCE((SELECT SUM(C7BLOQ.C7_QUANT - C7BLOQ.C7_QUJE) FROM "+ RetSqlName( "SC7" ) +" C7BLOQ " + CEOL
        cQuery += "WHERE C7BLOQ.C7_FILIAL = '"+ FWxFilial( 'SC7' ) +"' " + CEOL
        cQuery += "  AND C7BLOQ.C7_PRODUTO = B1.B1_COD " + CEOL
        cQuery += "  AND C7BLOQ.C7_RESIDUO <> 'S' " + CEOL
        cQuery += "  AND C7BLOQ.C7_ENCER   <> 'E' " + CEOL
        cQuery += "  AND C7BLOQ.C7_CONAPRO = 'B' " + CEOL						// identifica quantidade em pedido de compra com bloqueio
        cQuery += "  AND C7BLOQ.D_E_L_E_T_ = ' ' ),0) QTDBLOQ, "+ CEOL

        cQuery += "COALESCE((SELECT SUM(C7COMP.C7_QUANT - C7COMP.C7_QUJE) FROM "+ RetSqlName( "SC7" ) +" C7COMP " + CEOL
        cQuery += "WHERE C7COMP.C7_FILIAL = '"+ FWxFilial( 'SC7' ) +"' " + CEOL
        cQuery += "  AND C7COMP.C7_PRODUTO = B1.B1_COD " + CEOL
        cQuery += "  AND C7COMP.C7_RESIDUO <> 'S' " + CEOL
        cQuery += "  AND C7COMP.C7_ENCER   <> 'E' " + CEOL
        cQuery += "  AND C7COMP.C7_CONAPRO <> 'B' " + CEOL						// Pedidos em carteira sem bloqueio
        cQuery += "  AND C7COMP.D_E_L_E_T_ = ' ' ),0) QTDCOMP, " + CEOL

        cQuery += "COALESCE( ( SELECT MIN(TEMP.PRVENT) FROM ( " + CEOL
        cQuery += "SELECT MIN( C7COMP.C7_DATPRF ) AS PRVENT FROM "+ RetSqlName( 'SC7' ) +" C7COMP " + CEOL
        cQuery += "WHERE C7COMP.C7_FILIAL  = '"+ FWxFilial( 'SC7' ) +"' " + CEOL
        cQuery += "  AND C7COMP.C7_PRODUTO = B1.B1_COD " + CEOL
        cQuery += "  AND C7COMP.C7_DATPRF  <> '        ' " + CEOL
        cQuery += "  AND C7COMP.C7_RESIDUO <> 'S' " + CEOL
        cQuery += "  AND C7COMP.C7_ENCER   <> 'E' " + CEOL
        cQuery += "  AND C7COMP.C7_CONAPRO <> 'B' " + CEOL
        cQuery += "  AND C7COMP.D_E_L_E_T_ = ' ' " + CEOL
        cQuery += "UNION "+ CEOL
        cQuery += "SELECT MIN( C2.C2_DATPRF ) AS PRVENT FROM "+ RetSqlName( "SC2" ) +" C2 " + CEOL
        cQuery += "WHERE C2.C2_FILIAL  = '"+ FWxFilial( 'SC2' ) +"' "+ CEOL
        cQuery += "  AND C2.C2_PRODUTO = B1.B1_COD "+ CEOL
        cQuery += "  AND C2.C2_DATRF   = '        ' "+ CEOL
        cQuery += "  AND ( C2.C2_QUANT - C2.C2_QUJE ) > 0 "+ CEOL
        cQuery += "  AND C2.D_E_L_E_T_ = ' ' " + CEOL
        
        // Adiciona tratativa para setar alias na query conforme modelo do banco de dados utilizado
        if cDB $ "ORACLE|SQLSERVER"
            cQuery += ") TEMP " + CEOL
        else
            cQuery += ") AS TEMP " + CEOL
        endif
        cQuery += "), '"+ Space(8) +"' ) PRVENT, " + CEOL

        cQuery += "COALESCE( ( SELECT SUM( C1.C1_QUANT ) FROM "+ RetSqlName( 'SC1' ) +" C1 " + CEOL
        cQuery += "WHERE C1.C1_FILIAL  = '"+ FWxFilial( 'SC1' ) +"' " + CEOL
        cQuery += "  AND C1.C1_PRODUTO = B1.B1_COD " + CEOL
        cQuery += "  AND C1.C1_PEDIDO  = '"+ Space( TAMSX3( 'C1_PEDIDO' )[1] ) +"' " + CEOL
        cQuery += "  AND C1.C1_RESIDUO = ' ' " + CEOL
        cQuery += "  AND C1.D_E_L_E_T_ = ' ' " + CEOL
        cQuery += " ),0 ) QTDSOL, " + CEOL                      // Quantidade em solicitação de compra

        cQuery += "COALESCE( ( SELECT SUM( C2.C2_QUANT - C2.C2_QUJE ) FROM "+ RetSqlName( 'SC2' ) +" C2 " + CEOL
        cQuery += "WHERE C2.C2_FILIAL  = '"+ FWxFilial( 'SC2' ) +"' " + CEOL
        cQuery += "  AND C2.C2_PRODUTO = B1.B1_COD " + CEOL
        cQuery += "  AND C2.C2_DATRF   = '"+ Space(8) +"' " + CEOL
        cQuery += "  AND C2.D_E_L_E_T_ = ' ' " + CEOL
        cQuery += " ), 0 ) ORDPROD " + CEOL         // Quantidade em processo de produção

        if ! isInCallStack( 'U_GMINDPRO' )
            cQuery += ", " + CEOL
            // Quando MPs, consumo médio deve ser o cálculo do consumo médio do produto previsto para os próximos X dias
            if len( aMPs ) > 0
                cQuery += "CASE "+ CEOL
                aEval( aMPs, {|x| cQuery += "WHEN B1.B1_COD = '"+ x[1] +"' THEN "+ cValToChar( x[2] ) +" "+ CEOL } )
                cQuery += "END "+ "CONMED, " + CEOL
            else
                cQuery += "COALESCE( "+ "CONMED,0.0001) "+ "CONMED, " + CEOL
            endif
            cQuery += "COALESCE( "+ "INDINC,0) "+ "INDINC " + CEOL

            // Campos da análise reversa de estruturas (constantes quando desabilitada, para manter as colunas do UNION ALL)
            if lRevFil
                cQuery += ", COALESCE( RV.NECREV, -1 ) NECREV, COALESCE( RV.ISCOMP, 'N' ) ISCOMP " + CEOL
            else
                cQuery += ", -1 NECREV, 'N' ISCOMP " + CEOL
            endif
        endif

        // Adiciona os campos customizados à query de captura dos dados
        if len(aCustom) > 0
            aEval( aCustom, {|x| cQuery += ", "+ x } )
            cQuery += " "
        endif

        cQuery += "FROM "+ RetSqlName( 'SB1' ) +" B1 " + CEOL
        
        if len( aMPs ) > 0 .or. ! Empty( aFilters[3] )
            
            if aConf[22] $ '2|3' .or. len( aMPs ) > 0   // 2=Prod.x Fornecedor ou 3=Hist.Compras 
                
                // Se o fornecedor for informado, o join é exato, do contrário, apresenta os produtos sem fornecedor
                if len( aMPs ) > 0
                    cQuery += "LEFT JOIN "+ RetSqlName( 'SA5' ) +" A5 " + CEOL
                else
                    cQuery += "INNER JOIN "+ RetSqlName( 'SA5' ) +" A5 " + CEOL
                endif
                cQuery += " ON A5.A5_FILIAL = '"+ FWxFilial( 'SA5' ) +"' "+ CEOL
                cQuery += "AND A5.A5_PRODUTO = B1.B1_COD " + CEOL
                if len( aMPs ) == 0 .and. ! Empty( aFilters[3] )      // Quando fornecedor é informado, faz join com a tabela de fornecedores para filtrar apenas os produtos do fornecedor informado
                    cQuery += "AND A5.A5_FORNECE = '"+ aFilters[3] +"' " + CEOL
                endif
                if len( aMPs ) == 0 .and. ! Empty( aFilters[6] )   // Quando loja é informada, utiliza também no filtro
                    cQuery += "AND A5.A5_LOJA = '"+ aFilters[6] +"' " + CEOL
                endif
                cQuery += "AND A5.D_E_L_E_T_ = ' ' " + CEOL

                // Se o fornecedor for informado, o join é exato, do contrário, apresenta os produtos sem fornecedor
                if len( aMPs ) > 0
                    cQuery += "LEFT JOIN "+ RetSqlName( 'SA2' ) +" A2 "+ CEOL
                else
                    cQuery += "INNER JOIN "+ RetSqlName( 'SA2' ) +" A2 "+ CEOL
                endif
                cQuery += " ON A2.A2_FILIAL  = '"+ FWxFilial( 'SA2' ) +"' "+ CEOL    
                cQuery += "AND A2.A2_COD     = A5.A5_FORNECE " + CEOL
                cQuery += "AND A2.A2_LOJA    = A5.A5_LOJA " + CEOL
                cQuery += "AND A2.A2_MSBLQL  <> '1' "+ CEOL
                cQuery += "AND A2.D_E_L_E_T_ = ' ' "+ CEOL

            else

                // Se o fornecedor for informado, o join é exato, do contrário, apresenta os produtos sem fornecedor
                cQuery += "INNER JOIN "+ RetSqlName( 'SA2' ) +" A2 "+ CEOL
                cQuery += " ON A2.A2_FILIAL  = '"+ FWxFilial( 'SA2' ) +"' "+ CEOL    
                cQuery += "AND A2.A2_COD     = B1.B1_PROC "+ CEOL
                cQuery += "AND A2.A2_LOJA    = B1.B1_LOJPROC "+ CEOL
                if ! Empty( aFilters[3] )      // Quando fornecedor é informado, faz join com a tabela de fornecedores para filtrar apenas o fornecedor informado
                    cQuery += "AND A2.A2_COD = '"+ aFilters[3] +"' " + CEOL
                endif
                if ! Empty( aFilters[6] )       // Quando a loja do fornecedor for informada, utiliza no filtro
                    cQuery += "AND A2.A2_LOJA = '"+ aFilters[6] +"' " + CEOL
                endif
                cQuery += "AND A2.A2_MSBLQL   <> '1' "+ CEOL
                cQuery += "AND A2.D_E_L_E_T_  = ' ' "+ CEOL

            endif

        endif

        // Quando a demanda vier da rotina de recálculo de índices, desconsidera os índices existentes
        if ! isInCallStack( 'U_GMINDPRO' )
            cQuery += "LEFT JOIN "+ cZB3 +" "+ cZB3 +" " + CEOL
            cQuery += " ON "+ cZB3 +".FILIAL = '"+ cFilAnt +"' " + CEOL
            cQuery += "AND "+ cZB3 +".PROD   = B1.B1_COD " + CEOL
            // Data do ultimo recalculo concluido com sucesso para ESTA filial, via MV_X_PNC12 (ver
            // captura de dDtCalc no inicio do loop acima) - volta a usar o parametro em vez do
            // MAX(DTREF), que considerava um recalculo ainda em andamento (incompleto) como se fosse
            // o mais recente, deixando o consumo medio inconsistente enquanto o JOB nao termina
            cQuery += "AND "+ cZB3 +".DTREF   = '"+ DtoS( dDtCalc ) +"' " + CEOL
            cQuery += "AND "+ cZB3 +".D_E_L_E_T_ = ' ' " + CEOL
        endif

        // Resultado materializado da análise reversa de estruturas (quando habilitada para a filial)
        if lRevFil
            cQuery += "LEFT JOIN PNC_RVCALC_"+ cEmpAnt +" RV " + CEOL
            cQuery += " ON RV.FILIAL = '"+ cFilAnt +"' " + CEOL
            cQuery += "AND RV.PROD   = B1.B1_COD " + CEOL
            cQuery += "AND RV.DTCALC = ( SELECT MAX(RVDT.DTCALC) FROM PNC_RVCALC_"+ cEmpAnt +" RVDT WHERE RVDT.FILIAL = '"+ cFilAnt +"' AND RVDT.D_E_L_E_T_ = ' ' ) " + CEOL
            cQuery += "AND RV.D_E_L_E_T_ = ' ' " + CEOL
        endif

        cQuery += "WHERE B1.B1_FILIAL  = '"+ FWxFilial( 'SB1' ) +"' "+ CEOL 
        
        if len( aMPs ) == 0 .and. ! Empty( aFilters[5] ) 
            cQuery += "  AND B1.B1_COD "+ iif( lLike, 'LIKE', '=' ) +" '"+ StrTran( iif( lLike, AllTrim(aFilters[5]), aFilters[5]),'*','%') +"' "+ CEOL                 // Filtra pelo código do produto
        elseif len( aMPs ) > 0
            cQuery += "  AND B1.B1_COD IN ( "+ cMPs +" ) " + CEOL
        endif
        
        // Filtra pelo grupo do produto que determina sua classificação quanto a tabela de preços do fornecedor
        // ESPECIFICO GMAD MADECENTER
        if SB1->( FieldPos( 'B1_XGPTP' ) ) > 0 .and. len( aMPs ) == 0
            if len(aFilters) >= 8 .and. ValType(aFilters[7]) == 'C' .and. ! Empty( aFilters[7] )
                cQuery += "  AND B1.B1_XGPTP LIKE '"+ AllTrim(aFilters[7]) +"%' " + CEOL			// Filtra pelo grupo de produtos
            endif
        endif

        cQuery += "  AND B1.B1_MSBLQL  <> '1' " + CEOL				// Faz leitura apenas dos itens ativos
        // No filtro por IA os tipos são opcionais (a IA pode não restringir tipos): evita gerar "IN ()"
        if len( aMPs ) == 0 .and. ( ! lModoIA .or. ! Empty( cTypes ) )
            cQuery += "  AND B1.B1_TIPO IN ( "+ cTypes +" ) " + CEOL	// Considera apenas tipos de produtos informados pelo usuário
        endif
        if len( aMPs ) == 0
            cQuery += "  AND B1.B1_MRP     = 'S' " + CEOL				// Apenas os produtos que devem entrar no MRP (não se aplica à consulta de MPs específicas)
        endif
        
        // Filtro por rótulos dos produtos (vínculos na filial do SB1 desta filial)
        if lRotFil
            cRotCond := ""
            if ! Empty( cRotIds )
                cRotCond += "EXISTS ( SELECT 1 FROM PNC_LABEL_PROD_"+ cEmpAnt +" LP " +;
                            "INNER JOIN PNC_LABEL_"+ cEmpAnt +" LB ON LB.ID = LP.LABELID AND LB.D_E_L_E_T_ = ' ' " +;
                            "WHERE LP.FILIAL = '"+ FWxFilial( 'SB1' ) +"' AND LP.PROD = B1.B1_COD " +;
                            "AND LP.LABELID IN ( "+ cRotIds +" ) AND LP.D_E_L_E_T_ = ' ' ) "
            endif
            if lRotSem
                if ! Empty( cRotCond )
                    cRotCond += "OR "
                endif
                cRotCond += "NOT EXISTS ( SELECT 1 FROM PNC_LABEL_PROD_"+ cEmpAnt +" LP " +;
                            "INNER JOIN PNC_LABEL_"+ cEmpAnt +" LB ON LB.ID = LP.LABELID AND LB.D_E_L_E_T_ = ' ' " +;
                            "WHERE LP.FILIAL = '"+ FWxFilial( 'SB1' ) +"' AND LP.PROD = B1.B1_COD " +;
                            "AND LP.D_E_L_E_T_ = ' ' ) "
            endif
            if Empty( cRotCond )
                cRotCond := "0=1 "
            endif
            cQuery += "  AND ( "+ cRotCond +") " + CEOL
        endif

        if ValType( aTmp ) == 'A' .and. Len( aTmp ) > 0 .and. len( aMPs ) == 0
            For nX := 1 to Len( aTmp )
                cQuery += "  AND B1.B1_DESC LIKE '%"+ aTmp[nX] +"%' " + CEOL
            Next nX
        EndIf

        // Verifica se o filtro de fornecedor padrão foi informado na pesquisa de produtos
        if len( aMPs ) == 0 .and. ! Empty( aFilters[4] ) 
            cQuery += "  AND B1."+ cFdGroup +" LIKE '"+ aFilters[4] +"%' " + CEOL
        endif

        // Tratativa de segurança para evitar filtro vazio quando usuário apertar botão de cancelar
        if len( aMPs ) == 0 .and. aFilters[len(aFilters)]
            cQuery += "  AND 0=1 " + CEOL
        endif
        
        cQuery += "  AND B1.D_E_L_E_T_ = ' ' " + CEOL

        if nFil < len( _aFil )
            cQuery += "UNION ALL "+ CEOL
        endif
    next nFil

    if cDB $ "ORACLE|SQLSERVER"
        cQuery += ") TEMP " + CEOL
    else
        cQuery += ") AS TEMP " + CEOL
    endif
    // Filtro por IA: aplicado somente sobre as colunas da tabela derivada TEMP; filial, D_E_L_E_T_ e os demais
    // filtros obrigatórios continuam na query interna
    if lModoIA
        cQuery += "WHERE ( "+ cAIWhere +" ) " + CEOL
    endif
    cQuery += "ORDER BY TEMP.B1_COD, TEMP.B1_DESC, TEMP.FILIAL "	+ CEOL

    // Devolve posicionamento na filial de origem
    cFilAnt := cFilHist

    FWLogMsg( 'INFO', /*cTransactionId*/, 'SMARTSUPPLY', 'JSQRYINF', '', '01', cQuery )
return cQuery

/*/{Protheus.doc} hlp
Função facilitadora para utilização da função Help do Protheus
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 08/04/2024
@param cTitle, character, Titulo da janela
@param cFail, character, Informações sobre a falha
@param cHelp, character, Informações com texto de ajuda
/*/
static function hlp( cTitle, cFail, cHelp )
return Help( ,, cTitle,, cFail, 1, 0, NIL, NIL, NIL, NIL, NIL,{ cHelp } )

/*/{Protheus.doc} RuptWF
Retorna conteúdo do html base para montagem de e-mail de alerta de ruptura de estoque
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 1/2/2025
@return character, cWF
/*/
user function RuptWF()

    local cWF := "" as character

    cWF += '<!DOCTYPE html>' + CEOL
    cWF += '<html>' + CEOL
    cWF += CEOL
    cWF += '	<head>' + CEOL
    cWF += '		<meta http-equiv="Content-Language" content="en-us">' + CEOL
    cWF += '		<meta http-equiv="Content-Type" content="text/html; charset=windows-1252">' + CEOL
    cWF += '		<title>Workflow %EMPRESA%</title>' + CEOL
    cWF += '	</head>' + CEOL
    cWF += '	<body style="font-family: Arial, Tahoma, Calibri, sans-serif; font-size:14px; font-weight: normal; " >' + CEOL
    cWF += '		<p style="color: #ff8000; font-weight: bold">%TITULOMSG%</p>' + CEOL
    cWF += '		<p> ' + CEOL
    cWF += '			<b> A T E N Ç Ã O </b>, ' + CEOL
    cWF += '		</p>' + CEOL
    cWF += CEOL
    cWF += '		<p style="text-align: justify" >Com base na análise de materiais realizada em ' + CEOL
    cWF += '			<b> %DATAHORA%</b> ' + CEOL
    cWF += '			, foram identificados alguns itens com risco de ruptura de estoque. São eles: '+ CEOL
    cWF += '		</p>' + CEOL
    cWF += CEOL
    cWF += '		<table style="width:100%; border-collapse: collapse">' + CEOL
    cWF += '			<tr>' + CEOL
    cWF += '				<td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); color:white; border-top-left-radius: 5px;" align="center"> Produto </td>' + CEOL
    cWF += '				<td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); color:white; " align="center"> Descrição </td>' + CEOL
    cWF += '				<td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); color:white; " align="center"> Cons. Medio(D) </td>' + CEOL
    cWF += '				<td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); color:white; " align="center"> Tp Dia </td>' + CEOL
    cWF += '				<td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); color:white; " align="center"> Dur. Estoque(D) </td>' + CEOL
    cWF += '				<td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); color:white; " align="center"> Nec. Compra </td>' + CEOL
    cWF += '				<td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); color:white; " align="center"> Estoq. Atual </td>'+ CEOL
    cWF += '				<td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); color:white; " align="center"> Empenho (Reserva) </td>' + CEOL
    cWF += '				<td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); color:white; " align="center"> Qtde Comprada </td>' + CEOL
    cWF += '				<td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); color:white; " align="center"> Prev. Entrega </td>' + CEOL
    cWF += '				<td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); color:white; " align="center"> T. Entrega (Dias) </td>'+ CEOL
    cWF += '				<td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); color:white; border-top-right-radius: 5px;" align="center"> Detalhamento </td>' + CEOL
    cWF += '			</tr>' + CEOL
    cWF += '		<tr>' + CEOL
    cWF += '				<td style="border-left: 1px solid rgb(204, 109, 20); background-color: %it.clproduto%" align="left">' + CEOL
    cWF += '					<font size="2">%IT.PRODUTO% </font></td>' + CEOL
    cWF += '				<td style="border-collapse: collapse; border-spacing: 5px; padding: 10px; background-color: %it.cldescricao%" align="left">' + CEOL
    cWF += '					<font size="2">%IT.DESCRICAO% </font></td>' + CEOL
    cWF += '				<td style="border-collapse: collapse; border-spacing: 5px; padding: 10px; background-color: %it.clconsumo%" align="right">' + CEOL
    cWF += '					<font size="2">%IT.CONSUMO% </font></td>' + CEOL
    cWF += '				<td style="border-collapse: collapse; border-spacing: 5px; padding: 10px; background-color: %it.cltipodia%" align="center">' + CEOL
    cWF += '					<font size="2">%IT.TIPODIA% </font></td>' + CEOL
    cWF += '				<td style="border-collapse: collapse; border-spacing: 5px; padding: 10px; background-color: %it.clduracao%" align="center">' + CEOL
    cWF += '					<font size="2">%IT.DURACAO% </font></td>' + CEOL
    cWF += '				<td style="border-collapse: collapse; border-spacing: 5px; padding: 10px; background-color: %it.clnecessidade%" align="right">' + CEOL
    cWF += '					<font size="2">%IT.NECESSIDADE% </font></td>' + CEOL
    cWF += '				<td style="border-collapse: collapse; border-spacing: 5px; padding: 10px; background-color: %it.clestoque%" align="right">' + CEOL
    cWF += '					<font size="2">%IT.ESTOQUE% </font></td>' + CEOL
    cWF += '				<td style="border-collapse: collapse; border-spacing: 5px; padding: 10px; background-color: %it.clempenho%" align="right">' + CEOL
    cWF += '					<font size="2">%IT.EMPENHO% </font></td>' + CEOL
    cWF += '				<td style="border-collapse: collapse; border-spacing: 5px; padding: 10px; background-color: %it.clcomprado%" align="right">' + CEOL
    cWF += '					<font size="2">%IT.COMPRADO% </font></td>' + CEOL
    cWF += '				<td style="border-collapse: collapse; border-spacing: 5px; padding: 10px; background-color: %it.clprevisao%" align="center">' + CEOL
    cWF += '					<font size="2">%IT.PREVISAO% </font></td>' + CEOL
    cWF += '				<td style="border-collapse: collapse; border-spacing: 5px; padding: 10px; background-color: %it.clldtime%" align="center">' + CEOL
    cWF += '					<font size="2">%IT.LDTIME% </font></td>' + CEOL
    cWF += '				<td style="border-right: 1px solid rgb(204, 109, 20);  background-color: %it.clmensagem%" align="left">' + CEOL
    cWF += '					<font size="2">%IT.MENSAGEM% </font></td>' + CEOL
    cWF += '			</tr>' + CEOL
    cWF += '			<tr>' + CEOL
    cWF += '				 <td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); border-bottom-left-radius: 5px; " ></td>' + CEOL
    cWF += '				 <td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); color: white"></td>' + CEOL
    cWF += '				 <td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); color: white"></td>' + CEOL
    cWF += '				 <td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); color: white"></td>' + CEOL
    cWF += '				 <td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); color: white"></td>' + CEOL
    cWF += '				 <td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); color: white"></td>' + CEOL
    cWF += '				 <td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); color: white"></td>' + CEOL
    cWF += '				 <td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); color: white"></td>' + CEOL
    cWF += '				 <td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); color: white"></td>' + CEOL
    cWF += '				 <td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); color: white"></td>' + CEOL
    cWF += '				 <td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); color: white"></td>' + CEOL
    cWF += '				 <td style="border-spacing: 5px; padding: 10px; background: linear-gradient(to bottom, rgb(240, 128, 24) 0%,rgb(204, 109, 20) 100%); border-bottom-right-radius: 5px; color: white" align="right" ></td>' + CEOL
    cWF += '			</tr>' + CEOL
    cWF += '		</table>' + CEOL
    cWF += '		</br>' + CEOL
    cWF += CEOL
    cWF += '		<span style="font-family:  Tahoma, Calibri, sans-serif; color:#FF8000;"><font size="1">' + CEOL
    cWF += '			</br>' + CEOL
    cWF += '			<hr noshade color="#FF8000" size="0.5px">' + CEOL
    cWF += '				<p align="left">' + CEOL
    cWF += '					<b>Esta mensagem foi enviada de maneira automática pelos nossos sitemas, portanto, não há necessidade de resposta.</b>' + CEOL
    cWF += '				</p>' + CEOL
    cWF += ' 			</hr>' + CEOL
    cWF += CEOL
    cWF += '		</span>' + CEOL
    cWF += '	</body>' + CEOL
    cWF += '</html>' + CEOL

return cWF

/*/{Protheus.doc} JSCLISM0
Retorna vetor com cliente + filial dos cadastros que possuem ligação com filiais da empresa corrente cadastradas no sistema
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 1/22/2025
@return array, aCliSM0
/*/
User Function JSCLISM0()
return getCliSM0()

/*/{Protheus.doc} JSQRYSAI
Query para leitura das saidas de produtos que tem relação com venda de produtos do grupo econômico
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 1/15/2025
@param cProduto, character, ID do produto
@param dDe, date, inídio da faixa de pesquisa de vendas pela data de emissao
@param dAte, date, fim da faixa de pesquisa de vendas pela data de emissao
@param _aFil, array, vetor de filiais selecionadas pelo usuário
@return character, cQuery
/*/
user function JSQRYSAI( cProduto, dDe, dAte, _aFil )
    
    local cQuery   := "" as character
    local aCliSM0  := {} as array
    local cCliSM0  := "" as character
    local nAux     := 0  as numeric
    local cFilHist := cFilAnt
    local nFil     := 0 as numeric
    local cDB      := TCGETDB()
    local lPEPNC08  := ExistBlock( 'PEPNC08' )
    local xPEPNC08  := nil
    local lTrfFil   := .F. as logical

    default _aFil    := {}
    default cProduto := ""

    aCliSM0 := getCliSM0()
    if len( aCliSM0 ) > 0
        aEval( aCliSM0, {|x| nAux++, cCliSM0 += "'"+ x[1] + x[2] +"'" + iif( nAux < len(aCliSM0), ',', '' ) } )
    endif

    for nFil := 1 to len( _aFil )
        cFilAnt := _aFil[nFil]
        lTrfFil := U_JSTRFFIL( cFilAnt )    // Indica se a filial considera movimentações intra-grupo no cálculo de média de consumo

        // cQuery deve ACUMULAR (+=) entre as iterações do laço, nunca ser reatribuído (:=) - com ":="
        // aqui, cada filial processada sobrescrevia o UNION ALL das filiais anteriores, fazendo a
        // função retornar apenas os dados da última filial do vetor _aFil em vez da soma de todas
        // (bug visível ao chamar com múltiplas filiais de uma vez, como a barra "Mês Atual" do
        // gráfico misto - getMedia(aFilMis,...) - que ficava restrita a uma única filial)
        cQuery += "SELECT " + CEOL
        cQuery += "  'V' AS TIPO, D2.D2_FILIAL, D2.D2_COD, D2.D2_DOC, D2.D2_SERIE, D2.D2_EMISSAO, D2.D2_CLIENTE, D2.D2_LOJA, " + CEOL
        cQuery += "  A1.A1_NOME, D2.D2_LOCAL, D2.D2_QUANT " + CEOL
        cQuery += "FROM "+ RetSqlName( 'SD2' ) +" D2 " + CEOL
                    
        cQuery += "INNER JOIN "+ RetSqlName( 'SF4' ) +" F4 " + CEOL
        cQuery += " ON F4.F4_FILIAL  = '"+ FWxFilial( 'SF4' ) +"' "+ CEOL
        cQuery += "AND F4.F4_CODIGO  = D2.D2_TES "+ CEOL
        cQuery += "AND F4.F4_ESTOQUE = 'S' "+ CEOL
        cQuery += "AND F4.D_E_L_E_T_ = ' ' "+ CEOL

        cQuery += "INNER JOIN "+ RetSqlName( 'SA1' ) +" A1 " + CEOL
        cQuery += "  ON A1.A1_FILIAL  = '"+ FWxFilial( 'SA1' ) +"' "+ CEOL
        cQuery += " AND A1.A1_COD     = D2.D2_CLIENTE "+ CEOL
        cQuery += " AND A1.A1_LOJA    = D2.D2_LOJA "+ CEOL
        cQuery += " AND A1.D_E_L_E_T_ = ' ' "+ CEOL

        cQuery += "WHERE D2.D2_FILIAL  = '"+ FWxFilial( 'SD2' ) +"' "+ CEOL
        cQuery += "  AND D2.D2_TIPO    = 'N' "+ CEOL
        cQuery += "  AND D2.D2_EMISSAO BETWEEN '"+ DtoS( dDe ) +"' AND '"+ DtoS( dAte ) +"' " + CEOL
        if ! Empty( cCliSM0 ) .and. ! lTrfFil       // Se houver clientes cadastrados que estão dentro do mesmo grupo econômico e a filial não considerar transferências intra-grupo
            cQuery += "  AND CONCAT( D2.D2_CLIENTE, D2.D2_LOJA ) NOT IN ( "+ cCliSM0 +" ) " + CEOL
        endif
        if ! Empty( cProduto )
            cQuery += "  AND D2.D2_COD     = '"+ cProduto +"' " + CEOL
        endif
        cQuery += "  AND D2.D_E_L_E_T_ = ' ' " + CEOL

        if lPEPNC08
            // Ponto de entrada que permite modificar a query de análise das movimentações de saída para o produto
            // Parâmetro 1: Indica o local da chamada do PE, sendo 1- contagem dos registros de saída do produto
            //													   2- contagem dos registros de movimentações internas ou OPs para o produto
            //													   3- soma das quantidades de saída do produto
            //													   4- soma das quantidades de movimentações internas ou OPs para o produto
            //													   5- conta quantos documentos de saída foram emitidos no período
            //													   6- conta quantas movimentações ou ops foram feitas no período
            //                                                     7- lê movimentações de saída do produto para exibição na tela de detalhamento de saídas
            //                                                     8- lê movimentações internas e/ou com OPs para o produto         
            // Parâmetro 2: Indica a query padrão do sistema
            // Retorno esperado: query completa modificada ou incrementada pronta para execução
            xPEPNC08 := ExecBlock( 'PEPNC08', .F., .F., { 7, cQuery } )
            if ValType( xPEPNC08 ) == 'C' .and. ! Empty( xPEPNC08 )
                cQuery := xPEPNC08
            endif
        endif

        cQuery += "UNION ALL "+ CEOL

        cQuery += "SELECT " + CEOL
        cQuery += "  'P' AS TIPO, D3.D3_FILIAL D2_FILIAL, D3.D3_COD D2_COD, COALESCE(C2.C2_NUM,D3.D3_DOC) D2_DOC, '"+ Space( TAMSX3('D2_SERIE')[1] ) +"' AS D2_SERIE, D3.D3_EMISSAO D2_EMISSAO, "
        cQuery += "  COALESCE( C6.C6_CLI,'"+ Space( TamSX3('D2_CLIENTE')[1] ) +"' ) D2_CLIENTE, "
        cQuery += "  COALESCE( C6.C6_LOJA, '"+ Space( TamSX3('D2_LOJA')[1] ) +"' ) D2_LOJA, "
        cQuery += "  COALESCE( A1.A1_NOME, '"+ Space( TamSX3('A1_NOME')[1] ) +"' ) A1_NOME, "
        cQuery += "  D3.D3_LOCAL AS D2_LOCAL, D3.D3_QUANT AS D2_QUANT " + CEOL
        cQuery += "FROM "+ RetSqlName( 'SD3' ) +" D3 " + CEOL

        cQuery += "LEFT JOIN "+ RetSqlname('SC2'  ) +" C2 " + CEOL
        cQuery += " ON C2.C2_FILIAL = '"+ FWxFilial( 'SC2' ) +"' " + CEOL
        if cDB == 'ORACLE'
            cQuery += "AND C2.C2_NUM || C2.C2_ITEM || C2.C2_SEQUEN = D3.D3_OP " + CEOL
        else
            cQuery += "AND CONCAT( CONCAT( C2.C2_NUM, C2.C2_ITEM ), C2.C2_SEQUEN ) = D3.D3_OP " + CEOL
        endif
        cQuery += "AND C2.D_E_L_E_T_ = ' ' " + CEOL

        cQuery += "LEFT JOIN "+ RetSqlName( 'SC6' ) +" C6 " + CEOL
        cQuery += " ON C6.C6_FILIAL  = '"+ FWxFilial( 'SC6' ) +"' " + CEOL
        cQuery += "AND C6.C6_NUM     = C2.C2_PEDIDO " + CEOL
        cQuery += "AND C6.C6_ITEM    = C2.C2_ITEMPV " + CEOL
        cQuery += "AND C6.D_E_L_E_T_ = ' ' " + CEOL

        cQuery += "LEFT JOIN "+ RetSqlName( 'SA1' ) +" A1 " + CEOL
        cQuery += " ON A1.A1_FILIAL  = '"+ FWxFilial( 'SA1' ) +"' "+ CEOL
        cQuery += "AND A1.A1_COD     = C6.C6_CLI "+ CEOL
        cQuery += "AND A1.A1_LOJA    = C6.C6_LOJA "+ CEOL
        cQuery += "AND A1.D_E_L_E_T_ = ' ' "+ CEOL

        cQuery += "WHERE D3.D3_FILIAL = '"+ FWxFilial( 'SD3' ) +"' "+ CEOL
        if ! Empty( cProduto )
            cQuery += "  AND D3.D3_COD    = '"+ cProduto +"' " + CEOL
        endif
        cQuery += "  AND D3.D3_EMISSAO BETWEEN '"+ DtoS( dDe ) +"' AND '"+ DtoS( dAte ) +"' " + CEOL
        cQuery += "  AND D3.D3_TM     >= '500' " + CEOL
        cQuery += "  AND ( D3.D3_OP     <> '"+ Space( TAMSX3('D3_OP')[1] ) +"' OR D3.D3_CF = 'RE0' ) " + CEOL
        cQuery += "  AND D3.D3_ESTORNO = ' ' " + CEOL
        cQuery += "  AND D3.D_E_L_E_T_ = ' ' " + CEOL

        if lPEPNC08
            // Ponto de entrada que permite modificar a query de análise das movimentações de saída para o produto
            // Parâmetro 1: Indica o local da chamada do PE, sendo 1- contagem dos registros de saída do produto
            //													   2- contagem dos registros de movimentações internas ou OPs para o produto
            //													   3- soma das quantidades de saída do produto
            //													   4- soma das quantidades de movimentações internas ou OPs para o produto
            //													   5- conta quantos documentos de saída foram emitidos no período
            //													   6- conta quantas movimentações ou ops foram feitas no período
            //                                                     7- lê movimentações de saída do produto para exibição na tela de detalhamento de saídas
            //                                                     8 - lê movimentações internas e/ou com OPs para o produto         
            // Parâmetro 2: Indica a query padrão do sistema
            // Retorno esperado: query completa modificada ou incrementada pronta para execução
            xPEPNC08 := ExecBlock( 'PEPNC08', .F., .F., { 8, cQuery } )
            if ValType( xPEPNC08 ) == 'C' .and. ! Empty( xPEPNC08 )
                cQuery := xPEPNC08
            endif
        endif

        if nFil < len( _aFil )
            cQuery += "UNION ALL "+ CEOL
        endif
        
    next nFil

    // Devolve a filial que o usuário estava conectado quando iniciou a função
    cFilAnt := cFilHist

return cQuery

/*/{Protheus.doc} getCliSM0
Obtém os clientes do cadastro que tem relação com as empresas do grupo econômico
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 1/15/2025
@return array, aCliSM0
/*/
static function getCliSM0()

    local aCliSM0 := {} as array
    local cQuery  := "" as character
    local cAlias  := "" as character

    cQuery := "SELECT DISTINCT A1.A1_COD, A1.A1_LOJA FROM SYS_COMPANY M0 "
    cQuery += "INNER JOIN "+ RetSqlName( 'SA1' ) +" A1 "
    cQuery += " ON A1.A1_FILIAL = '"+ FWxFilial( 'SA1' ) +"' " 
    cQuery += "AND A1.A1_CGC    = M0.M0_CGC "
    cQuery += "AND A1.D_E_L_E_T_ = ' ' "
    cQuery += "WHERE M0.M0_CGC LIKE '"+ SubStr( SM0->M0_CGC, 1, 8 ) +"%' "
    cQuery += "  AND M0.D_E_L_E_T_ = ' ' "

    cAlias := MPSysOpenQuery( cQuery )
    if ! ( cAlias )->( EOF() )
        while ! ( cAlias )->( EOF() )
            aAdd( aCliSM0, { ( cAlias )->A1_COD, ( cAlias )->A1_LOJA } )
            ( cAlias )->( DBSkip() )
        end
    endif
    ( cAlias )->( DBCloseArea() )

return aCliSM0

/*/{Protheus.doc} JSTRFFIL
Indica se a filial informada deve considerar as movimentações de transferência para empresas do mesmo grupo econômico (SYS_COMPANY) nos cálculos de média de consumo do SmartSupply
@type function
@version 20.0001
@author Jean Carlos Pandolfo Saggin
@since 08/07/2026
@param cFilTRF, character, ID da filial a ser consultada (default cFilAnt)
@return logical, lConsidera
/*/
user function JSTRFFIL( cFilTRF, lLimpaCache )

    local lConsidera := .F. as logical
    local cAlias     := "" as character
    local cTable     := "PNC_CONFIG_"+ cEmpAnt
    local nPos       := 0 as numeric

    // Cache por filial, válido durante toda a vida da thread: esta função é chamada repetidas
    // vezes por produto dentro de rotinas em loop (JSQRYSAI/getMedia/getMesAnt, acionadas por
    // U_GMINDPRO), e reabrir PNC_CONFIG_ a cada chamada nesse volume esgota os recursos da sessão,
    // causando falha silenciosa de DBUseArea ("Alias does not exist") mais adiante no lote.
    // Zerado via U_JSTRFFIL(, .T.) sempre que a configuração é regravada (ver saveCfg em JSMANPAR.prw)
    Static aCacheTRF := {}

    default cFilTRF     := cFilAnt
    default lLimpaCache := .F.

    if lLimpaCache
        aCacheTRF := {}
    endif

    nPos := aScan( aCacheTRF, {|x| x[1] == cFilTRF } )
    if nPos > 0
        return aCacheTRF[nPos][2]
    endif

    if TCCanOpen( cTable )
        cAlias := GetNextAlias()
        DBUseArea( .T., 'TOPCONN', cTable, cAlias, .F., .T. )
        ( cAlias )->( DBSetIndex( cTable +'_01' ) )
        if ( cAlias )->( DBSeek( cFilTRF ) ) .and. ( cAlias )->( FieldPos( 'TRFFIL' ) ) > 0
            lConsidera := AllTrim( ( cAlias )->TRFFIL ) == 'S'
        endif
        ( cAlias )->( DBCloseArea() )
    endif

    aAdd( aCacheTRF, { cFilTRF, lConsidera } )

return lConsidera

/*/{Protheus.doc} JSANAREV
Indica se a filial informada deve derivar a sugestão de compra dos produtos componentes a partir da análise reversa das estruturas (SG1) no SmartSupply
@type function
@version 20.0002
@author Jean Carlos Pandolfo Saggin
@since 09/07/2026
@param cFilRev, character, ID da filial a ser consultada (default cFilAnt)
@return logical, lAtivo
/*/
user function JSANAREV( cFilRev )

    local lAtivo := .F. as logical
    local cAlias := "" as character
    local cTable := "PNC_CONFIG_"+ cEmpAnt

    default cFilRev := cFilAnt

    if TCCanOpen( cTable )
        cAlias := GetNextAlias()
        DBUseArea( .T., 'TOPCONN', cTable, cAlias, .F., .T. )
        ( cAlias )->( DBSetIndex( cTable +'_01' ) )
        if ( cAlias )->( DBSeek( cFilRev ) ) .and. ( cAlias )->( FieldPos( 'ANAREV' ) ) > 0
            lAtivo := AllTrim( ( cAlias )->ANAREV ) == 'S'
        endif
        ( cAlias )->( DBCloseArea() )
    endif

return lAtivo

/*/{Protheus.doc} JSPERANA
Calcula o período de análise (dias úteis ou corridos, conforme a configuração TPDIAS da
filial) utilizado tanto pelo recálculo de índices (U_GMINDPRO) quanto pela atualização parcial
da análise reversa (U_JSREVSCH), evitando duplicar a regra em mais de um lugar.
@type function
@version 20.0003
@author Jean Carlos Pandolfo Saggin
@since 17/07/2026
@param aConfig, array, vetor de configurações internas da filial (U_JSGETCFG)
@param dRef, date, data de referência para o cálculo do período (default Date())
@return array, aPerAna - { dInicio, dFim }
/*/
user function JSPERANA( aConfig, dRef )

    local aPerAna := {} as array
    local nDUteis := 0 as numeric
    local nAux    := 0 as numeric

    default dRef := Date()

    if aConfig[15] == 'C'
        aPerAna := { dRef-(aConfig[14]-1), dRef }
    Else
        While nDUteis < aConfig[14]
            nDUteis := DateWorkDay( dRef - nAux, dRef, .T. /* lSaturday */, .F. /* lSunday */, .F. /* lHoliday */ )
            nAux++
        EndDo
        aPerAna := { dRef - nAux, dRef }
    EndIf

return aPerAna

/*/{Protheus.doc} JSLASTREV
Devolve a data/hora da última execução da fase de análise reversa de estruturas (último
DTEXEC materializado em PNC_RVCALC_<empresa> para a filial informada), formatada no mesmo
padrão dd/mm/aaaa hh:mm:ss usado por MV_X_PNC12. Diferente de MV_X_PNC12 (atualizado somente
pelo ciclo completo de U_GMINDPRO), este valor também reflete atualizações parciais realizadas
por U_JSREVSCH ao longo do dia. Devolve vazio quando a filial não tem análise reversa ativa
(U_JSANAREV) ou quando ainda não há nenhum cálculo materializado.
@type function
@version 20.0003
@author Jean Carlos Pandolfo Saggin
@since 20/07/2026
@param cFilRev, character, ID da filial a ser consultada (default cFilAnt)
@return character, cUltExec - data/hora do último cálculo reverso ("" quando não aplicável)
/*/
user function JSLASTREV( cFilRev )

    local cUltExec := "" as character
    local cDtExec  := "" as character
    local cTable   := "PNC_RVCALC_"+ cEmpAnt
    local cAlias   := "" as character
    local cQuery   := "" as character

    default cFilRev := cFilAnt

    if U_JSANAREV( cFilRev ) .and. TCCanOpen( cTable )

        cQuery := "SELECT MAX(DTEXEC) DTEXEC " + CEOL
        cQuery += "FROM "+ cTable +" " + CEOL
        cQuery += "WHERE FILIAL = '"+ cFilRev +"' " + CEOL
        cQuery += "  AND D_E_L_E_T_ = ' ' " + CEOL

        cAlias := GetNextAlias()
        DBUseArea( .T., 'TOPCONN', TcGenQry(,,cQuery), cAlias, .F., .T. )
        if ! ( cAlias )->( EOF() )
            cDtExec := AllTrim( ( cAlias )->DTEXEC )
        endif
        ( cAlias )->( DbCloseArea() )

        if Len( cDtExec ) == 14
            cUltExec := SubStr( cDtExec, 07, 02 ) +'/'+ SubStr( cDtExec, 05, 02 ) +'/'+ SubStr( cDtExec, 01, 04 ) +' '+;
                        SubStr( cDtExec, 09, 02 ) +':'+ SubStr( cDtExec, 11, 02 ) +':'+ SubStr( cDtExec, 13, 02 )
        endif

    endif

return cUltExec

/*/{Protheus.doc} JSAPLLOT
Aplica os ajustes de lote sobre uma quantidade de compra calculada: lote mínimo, lote econômico
(quando priorizado pela configuração PRILE) e múltiplo de embalagem - na mesma sequência utilizada
pelo cálculo de necessidade convencional (fCalNec do GMPAICOM).
@type function
@version 20.0002
@author Jean Carlos Pandolfo Saggin
@since 09/07/2026
@param nQtdCal, numeric, quantidade calculada antes dos ajustes de lote
@param nLotMin, numeric, lote mínimo do produto (B1_LM)
@param nLotEco, numeric, lote econômico do produto (B1_LE)
@param nQtdEmb, numeric, quantidade/múltiplo de embalagem do produto (B1_QE)
@param lPriLE, logical, indica se o lote econômico deve ser priorizado (configuração PRILE)
@return numeric, nQtdAju - quantidade ajustada
/*/
user function JSAPLLOT( nQtdCal, nLotMin, nLotEco, nQtdEmb, lPriLE )

    local nQtdAju := 0 as numeric

    default nQtdCal := 0
    default nLotMin := 0
    default nLotEco := 0
    default nQtdEmb := 0
    default lPriLE  := .F.

    nQtdAju := nQtdCal

    if nQtdAju > 0

        // Se a quantidade de compra não atingir o lote mínimo, altera para o lote mínimo
        if nQtdAju < nLotMin
            nQtdAju := nLotMin
        endif

        // Define a quantidade de compra com base no lote econômico
        if lPriLE .and. nLotEco > 0
            if ( nQtdAju % nLotEco ) != 0
                nQtdAju := ( Int( nQtdAju/nLotEco ) + 1 ) * nLotEco
            endif
        endif

        // Valida se quantidade da embalagem está cadastrada para tornar a demanda compatível com múltiplos da embalagem
        if nQtdEmb > 0
            if ( nQtdAju % nQtdEmb ) != 0
                nQtdAju := ( Int( nQtdAju/nQtdEmb ) + 1 ) * nQtdEmb
            endif
        endif

    endif

return nQtdAju

/*/{Protheus.doc} JSGETDB
Retorna o link para o banco de dados configurado nos parâmetros do cliente
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 22/08/2023
@return character, cSupabase
/*/
User Function JSGETDB()
return "https://mqdxpnvezumlldeusbmh.supabase.co"

/*/{Protheus.doc} JSGETKEY
Função para devolver ao requisitante a API key de comunicação com o banco
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 22/08/2023
@return character, cApiKey
/*/
User Function JSGETKEY()
return "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im1xZHhwbnZlenVtbGxkZXVzYm1oIiwicm9sZSI6ImFub24iLCJpYXQiOjE3Mzk1NjQxMjIsImV4cCI6MjA1NTE0MDEyMn0._bjK4yUSX6jlkWYKdwg4ou0VUBjJpIHkD5jZb4o3lqY"
 
 /*/{Protheus.doc} JSGETCFG
Função para leitura das configurações internas da rotina do painel de compras
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 18/07/2019
@param lAuto, logical, indica se a chamada da função foi realizada por rotina automática
/*/
user function JSGETCFG( lAuto )

    Local aArea   := GetArea()
	Local cAliCfg := AllTrim( SuperGetMv( 'MV_X_PNC03',,"999" ) ) 
	local cAlias  := "" as character
	Local cPref   := cAliCfg + '->' + cAliCfg + '_'
	local cTable  := "PNC_CONFIG_"+ cEmpAnt
	local aStruct := U_JSGETSTR( cTable )
	local nStruct := 0 as numeric
	local aAcho   := {} as array
	
	Private cCadastro := ""
    Private cDictVer  := Alltrim(SuperGetMv( 'MV_X_PNC20',,"00" ))
	
	Default lAuto := .F.
	
	// Verifica se o dicionário que está rodando no ambiente do cliente é compatível com tabelas de configurações via topconnect
	if !Empty(cDictVer) .and. cDictVer > "00"
		
		cAlias := GetNextAlias()
		cPref     := cAlias + '->' 
        
		DBUseArea( .T., 'TOPCONN', cTable, cAlias, .F., .F. )
		( cAlias )->( DBSetIndex( cTable + '_01' ) )

		// Caso não tenha encontrado registro referente a filial corrente, busca registro na tabela anterior (migração de
		// ambientes legados). Cliente novo não possui o alias da tabela antiga (MV_X_PNC03): nesse caso não há o que
		// migrar e o fluxo segue direto para o cadastro das configurações (aviso "Criar configurações?" -> U_JSMANPAR)
		if ! ( cAlias )->( DBSeek( cFilAnt ) ) .and. ! Empty( cAliCfg ) .and. cAliCfg != "999" .and. FWAliasInDic( cAliCfg )
			DbSelectArea( cAliCfg )
			( cAliCfg )->( DbSetOrder( 1 ) )
			If ( cAliCfg )->( DbSeek( FWxFilial( cAliCfg ) ) )

				RecLock( cAlias, .T. )
				for nStruct := 1 to len( aStruct )
					// Antes de realizar atribuição dos dados, verifica se existe a correlação entre os campos
                    if 'FILIAL' $ aStruct[nStruct][1]       // Ignora filial pois o compartilhamento pode ser diferente
                        ( cAlias )->( FieldPut( FieldPos( aStruct[nStruct][1] ), cFilAnt ) )
                    else
                        if ( cAlias )->( FieldPos( aStruct[nStruct][1] ) ) > 0 .and. ( cAliCfg )->( FieldPos( cAliCfg + '_'+ aStruct[nStruct][1] ) ) > 0
                            ( cAlias )->( FieldPut( FieldPos( aStruct[nStruct][1] ), ( cAliCfg )->( FieldGet( FieldPos( cAliCfg + '_'+ aStruct[nStruct][1] ) ) ) ) )
                        endif
                    endif
				next nStruct
				(cAlias)->(MsUnlock())

			endif
		endif

		// Verifica se foi possível identificar o cadastro das configurações
		if ( cAlias )->( DBSeek( cFilAnt ) )
			
			cPref := cAlias + '->'
			aConfig := {}
			aAdd( aConfig, &( cPref + 'PRJEST' ) )		// [01] - Projeção padrão de estoque em dias
			aAdd( aConfig, &( cPref + 'ITECRI' ) )		// [02] - Classificação de giro: Traz Itens críticos pré-selecionado?
			aAdd( aConfig, &( cPref + 'ITEALT' ) )		// [03] - Classificação de giro: Traz Itens alto giro pré-selecionado?
			aAdd( aConfig, &( cPref + 'ITEMED' ) )		// [04] - Classificação de giro: Traz Itens médio giro pré-selecionado?
			aAdd( aConfig, &( cPref + 'ITEBAI' ) )		// [05] - Classificação de giro: Traz Itens baixo giro pré-selecionado?
			aAdd( aConfig, &( cPref + 'ITESEM' ) )		// [06] - Classificação de giro: Traz Itens sem giro pré-selecionado?
			aAdd( aConfig, &( cPref + 'ITESOB' ) )		// [07] - Classificação de giro: Traz Itens sob demanda pré-selecionado?
			aAdd( aConfig, &( cPref + 'TIPANA' ) )		// [08] - Tipo de análise de sazonalidade do produto
			aAdd( aConfig, &( cPref + 'QTDANA' ) )		// [09] - Qtde de períodos para análise de sazonalidade do produto
			aAdd( aConfig, &( cPref + 'INDCRI' ) )		// [10] - Indice de insidência para produtos considerados críticos
			aAdd( aConfig, &( cPref + 'INDALT' ) )		// [11] - Indice de insidência para produtos considerados de alto giro
			aAdd( aConfig, &( cPref + 'INDMED' ) )		// [12] - Indice de insidência para produtos considerados de medio giro
			aAdd( aConfig, &( cPref + 'INDBAI' ) )		// [13] - Indice de insidência para produtos considerados de baixo giro
			aAdd( aConfig, &( cPref + 'TMPGIR' ) )		// [14] - Quantidade de tempo (em dias) para cálculo de giro dos produtos
			aAdd( aConfig, &( cPref + 'TPDIAS' ) )		// [15] - Tipo de dias (U=Uteis ou C=Corridos)
			aAdd( aConfig, &( cPref + 'LOCAIS' ) ) 		// [16] - Locais de estoque que o sistema vai realizar o somatório do saldo x produto
			aAdd( aConfig, &( cPref + 'USPDES' ) )		// [17] - Usuários a serem notificados quando um produto for sinalizado como descontinuado

			if ( cAlias )->( FieldPos( 'JUSPAD'  ) ) > 0
				aAdd( aConfig, &( cPref + 'JUSPAD' ) )	// [18] - Codigo da justificativa padrão para eventos não analisado de dias anteriores
			else
				aAdd( aConfig, ' ' )						
			endif
			
			// Valida existência do campo antes de prosseguir
			if ( cAlias )->( FieldPos( 'PRILE'  ) ) > 0	// [19] - Indica se prioriza lote econômico para sugestão da quantidade de compra
				aAdd( aConfig, &( cPref + 'PRILE'  ) )		
			else
				aAdd( aConfig, 'S' )					// [19] - Indica se prioriza lote econômico para sugestão da quantidade de compra
			endif

			if ( cAlias )->( FieldPos( 'CRIT' ) ) > 0
				aAdd( aConfig, StrTran( &( cPref + 'CRIT' ), ' ', '1' ) )		// Default 1=preço
			else
				aAdd( aConfig, '1' )					// [20] - Critério de escolha do melhor fornecedor 1=Preço 2=L.Time
			endif

			if ( cAlias )->( FieldPos( 'TIPOS' ) ) > 0 .and. ! Empty( &( cPref + 'TIPOS' ) )
				aAdd( aConfig, &( cPref + 'TIPOS' ) )
			else
				aAdd( aConfig, 'MP/ME' )				// [21] - Tipos de produtos a serem considerados para a central de compras separados por "/"
			endif

			if ( cAlias )->( FieldPos( 'RELFOR' ) ) > 0 .and. !Empty( &( cPref + 'RELFOR' ) )
				aAdd( aConfig, &( cPref + 'RELFOR' ) )
			else
				aAdd( aConfig, '1' )					// [22] - Indica a relação entre os produtos e o fornecedor (1=Fabricante 2=Prod.x Fornecedor ou 3=Hist.Compra)
			endif

			if ( cAlias )->( FieldPos( 'MAILWF' ) ) > 0
				aAdd( aConfig, &( cPref + 'MAILWF' ) )	// [23] - E-mail para envio de notificações de workflow
			else
				aAdd( aConfig, " " )
			endif

			if ( cAlias )->( FieldPos( 'EMSATU' ) ) > 0
				aAdd( aConfig, StrTran(&( cPref + 'EMSATU' )," ", "S" ) )	// [24] - Indica se deve deduzir empenho para compor o saldo atual do produto (default "S")
			else
				aAdd( aConfig, "S" )
			endif

			if ( cAlias )->( FieldPos( 'DHIST' ) ) > 0 .and. &( cPref + 'DHIST' ) > 0
				aAdd( aConfig, &( cPref + 'DHIST' ) )						// [25] - Indica o tempo em dias que o sistema deve manter gravado referente aos cálculos executados por produto
			else
				aAdd( aConfig, 30 )
			endif

			if ( cAlias )->( FieldPos( 'LOCPAD' ) ) > 0
				aAdd( aConfig, &( cPref + 'LOCPAD' ) )						// [26] - Indica um ID de armazém padrão (NNR) para compras quando o armazém utilizado pela empresa for diferente do armazém padrão do produto
			endif

			if ( cAlias )->( FieldPos( 'TPDOC' ) ) > 0
				aAdd( aConfig, iif( Empty( &( cPref + 'TPDOC' ) ), '1', &( cPref + 'TPDOC' ) ) )	// [27] - Indica o tipo de documento que será gerado no ato do fechamento do carrinho
			else
				aAdd( aConfig, '1' )
			endif

			if ( cAlias )->( FieldPos( 'MDPED' ) ) > 0
				aAdd( aConfig, iif( Empty( &( cPref + 'MDPED' ) ), 'N', &( cPref + 'MDPED' ) ) )	// [28] - Indica qual modelo do relatório de pedido de compras a ser utilizado N=Normal ou C=Customizado
			else
				aAdd( aConfig, 'N' )		// N=Normal ou C=Custom
			endif

			if ( cAlias )->( FieldPos( 'CMT' ) ) > 0
				aAdd( aConfig, iif( Empty( &( cPref + 'CMT' ) ), 'S', &( cPref + 'CMT' ) ) )		// [29] - Indica se ativa ou não a função Continuar mais tarde...
			else
				aAdd( aConfig, 'S' )		// S=Sim ou N=Não
			endif

            if ( cAlias )->( FieldPos( 'TRFFIL' ) ) > 0
				aAdd( aConfig, iif( Empty( &( cPref + 'TRFFIL' ) ), 'N', &( cPref + 'TRFFIL' ) ) )		// [30] - Indica se ativa ou não a função Transferência de Filial
			else
				aAdd( aConfig, 'N' )		// S=Sim ou N=Não
			endif

			if ( cAlias )->( FieldPos( 'CONSLT' ) ) > 0 .and. ! Empty( &( cPref + 'CONSLT' ) )
				aAdd( aConfig, &( cPref + 'CONSLT' ) )		// [31] - Indica se considera o lead time do fornecedor na previsão de demanda de compra da análise reversa
			else
				aAdd( aConfig, 'N' )		// S=Sim ou N=Não
			endif

			if ( cAlias )->( FieldPos( 'ULTORI' ) ) > 0 .and. ! Empty( &( cPref + 'ULTORI' ) )
				aAdd( aConfig, &( cPref + 'ULTORI' ) )		// [32] - Origem do último preço: 1=Última Nota de Entrada ou 2=Último Pedido de Compra
			else
				aAdd( aConfig, '1' )		// 1=Última Nota de Entrada (default) ou 2=Último Pedido de Compra
			endif
			if ( cAlias )->( FieldPos( 'MODNEC' ) ) > 0 .and. ! Empty( &( cPref + 'MODNEC' ) )
				aAdd( aConfig, &( cPref + 'MODNEC' ) )		// [33] - Modo de cálculo multi-filial: 1=Individual por Filial ou 2=Pool/Consolidado
			else
				aAdd( aConfig, '1' )		// 1=Individual por Filial (default) ou 2=Pool/Consolidado
			endif

			// Encerra o handle da PNC_CONFIG antes de retornar, evitando vazamento de área de trabalho
			( cAlias )->( DBCloseArea() )

			// Ajusta quantidade de dias de análise de giro conforme o tempo de operação da unidade
			aConfig[14] := checkIniOper( aConfig[14], aConfig[15] )

			// Configuração própria (PNC_CONFIG) localizada: torna-se a fonte autoritativa, sem consultar o dicionário legado
			RestArea( aArea )
			return aConfig
		Elseif !lAuto
			If Aviso( 'Criar configurações?','Os parâmetros internos ainda não foram configurados, deseja configurá-los agora?', {'Sim','Deixa pra lá'}, 3 ) == 1

				aAcho := {}
				aEval( aStruct, {|x| aAdd( aAcho, x[1] ) } )
				
				cCadastro := "Painel de Compras - Parâmetros"

				// Encerra o handle exclusivo desta área ANTES de abrir o JSMANPAR: o saveCfg (JSMANPAR.prw)
				// também precisa abrir esta mesma tabela em modo exclusivo para gravar, e mantê-la aberta
				// aqui bloqueia esse DBUseArea sem gerar erro de SQL (TcSQLError fica vazio) - só se
				// manifesta quando ainda não existe registro para a filial (cliente novo)
				( cAlias )->( DBCloseArea() )

				if U_JSMANPAR(/* nOpc - 3-Incluir, 4-Alterar */)
					RestArea( aArea )
					return U_JSGETCFG( lAuto )
				EndIf
			EndIf
		endif


	// Ambiente migrado (PNC_CONFIG disponível) sem configuração criada e sem interação do usuário
	// (chamada automática ou assistente cancelado): não consulta o dicionário legado
	// (Select > 0 evita fechar duas vezes quando o fluxo acima já encerrou a área antes do JSMANPAR)
	if Select( cAlias ) > 0
		( cAlias )->( DBCloseArea() )
	endif
	RestArea( aArea )
	return {}
	else

	// Fluxo legado (dicionário de dados do Protheus) - mantido apenas para ambientes ainda não migrados para PNC_CONFIG
	aConfig := {}
	
	// Valida existência do alias criado no ambiente para poder prosseguir
	if cEmpAnt != Nil .and. cFilAnt != Nil
		If Empty( cAliCfg ) .or. cAliCfg == "999"
			Return ( Nil )	
		EndIf
	Else
		Return ( Nil )
	EndIf
	
	DbSelectArea( cAliCfg )
	( cAliCfg )->( DbSetOrder( 1 ) )
	If ( cAliCfg )->( DbSeek( FWxFilial( cAliCfg ) ) )
		
		aAdd( aConfig, &( cPref + 'PRJEST' ) )		// [01] - Projeção padrão de estoque em dias
		aAdd( aConfig, &( cPref + 'ITECRI' ) )		// [02] - Classificação de giro: Traz Itens críticos pré-selecionado?
		aAdd( aConfig, &( cPref + 'ITEALT' ) )		// [03] - Classificação de giro: Traz Itens alto giro pré-selecionado?
		aAdd( aConfig, &( cPref + 'ITEMED' ) )		// [04] - Classificação de giro: Traz Itens médio giro pré-selecionado?
		aAdd( aConfig, &( cPref + 'ITEBAI' ) )		// [05] - Classificação de giro: Traz Itens baixo giro pré-selecionado?
		aAdd( aConfig, &( cPref + 'ITESEM' ) )		// [06] - Classificação de giro: Traz Itens sem giro pré-selecionado?
		aAdd( aConfig, &( cPref + 'ITESOB' ) )		// [07] - Classificação de giro: Traz Itens sob demanda pré-selecionado?
		aAdd( aConfig, &( cPref + 'TIPANA' ) )		// [08] - Tipo de análise de sazonalidade do produto
		aAdd( aConfig, &( cPref + 'QTDANA' ) )		// [09] - Qtde de períodos para análise de sazonalidade do produto
		aAdd( aConfig, &( cPref + 'INDCRI' ) )		// [10] - Indice de insidência para produtos considerados críticos
		aAdd( aConfig, &( cPref + 'INDALT' ) )		// [11] - Indice de insidência para produtos considerados de alto giro
		aAdd( aConfig, &( cPref + 'INDMED' ) )		// [12] - Indice de insidência para produtos considerados de medio giro
		aAdd( aConfig, &( cPref + 'INDBAI' ) )		// [13] - Indice de insidência para produtos considerados de baixo giro
		aAdd( aConfig, &( cPref + 'TMPGIR' ) )		// [14] - Quantidade de tempo (em dias) para cálculo de giro dos produtos
		aAdd( aConfig, &( cPref + 'TPDIAS' ) )		// [15] - Tipo de dias (U=Uteis ou C=Corridos)
		aAdd( aConfig, &( cPref + 'LOCAIS' ) ) 		// [16] - Locais de estoque que o sistema vai realizar o somatório do saldo x produto
		aAdd( aConfig, &( cPref + 'USPDES' ) )		// [17] - Usuários a serem notificados quando um produto for sinalizado como descontinuado

		if ( cAliCfg )->( FieldPos( cAliCfg + '_JUSPAD'  ) ) > 0
			aAdd( aConfig, &( cPref + 'JUSPAD' ) )	// [18] - Codigo da justificativa padrão para eventos não analisado de dias anteriores
		else
			aAdd( aConfig, ' ' )						
		endif
		
		// Valida existência do campo antes de prosseguir
		if ( cAliCfg )->( FieldPos( cAliCfg + '_PRILE'  ) ) > 0	// [19] - Indica se prioriza lote econômico para sugestão da quantidade de compra
			aAdd( aConfig, &( cPref + 'PRILE'  ) )		
		else
			aAdd( aConfig, 'S' )					// [19] - Indica se prioriza lote econômico para sugestão da quantidade de compra
		endif

		if ( cAliCfg )->( FieldPos( cAliCfg + '_CRIT' ) ) > 0
			aAdd( aConfig, StrTran( &( cPref + 'CRIT' ), ' ', '1' ) )		// Default 1=preço
		else
			aAdd( aConfig, '1' )					// [20] - Critério de escolha do melhor fornecedor 1=Preço 2=L.Time
		endif

		if ( cAliCfg )->( FieldPos( cAliCfg + '_TIPOS' ) ) > 0 .and. ! Empty( &( cPref + 'TIPOS' ) )
			aAdd( aConfig, &( cPref + 'TIPOS' ) )
		else
			aAdd( aConfig, 'MP/ME' )				// [21] - Tipos de produtos a serem considerados para a central de compras separados por "/"
		endif

		if ( cAliCfg )->( FieldPos( cAliCfg + '_RELFOR' ) ) > 0 .and. !Empty( &( cPref + 'RELFOR' ) )
			aAdd( aConfig, &( cPref + 'RELFOR' ) )
		else
			aAdd( aConfig, '1' )					// [22] - Indica a relação entre os produtos e o fornecedor (1=Fabricante 2=Prod.x Fornecedor ou 3=Hist.Compra)
		endif

		if ( cAliCfg )->( FieldPos( cAliCfg + '_MAILWF' ) ) > 0
			aAdd( aConfig, &( cPref + 'MAILWF' ) )	// [23] - E-mail para envio de notificações de workflow
		else
			aAdd( aConfig, " " )
		endif

		if ( cAliCfg )->( FieldPos( cAliCfg + '_EMSATU' ) ) > 0
			aAdd( aConfig, StrTran(&( cPref + 'EMSATU' )," ", "S" ) )	// [24] - Indica se deve deduzir empenho para compor o saldo atual do produto (default "S")
		else
			aAdd( aConfig, "S" )
		endif

		if ( cAliCfg )->( FieldPos( cAliCfg + '_DHIST' ) ) > 0 .and. &( cPref + 'DHIST' ) > 0
			aAdd( aConfig, &( cPref + 'DHIST' ) )						// [25] - Indica o tempo em dias que o sistema deve manter gravado referente aos cálculos executados por produto
		else
			aAdd( aConfig, 30 )
		endif

		if ( cAliCfg )->( FieldPos( cAliCfg + '_LOCPAD' ) ) > 0
			aAdd( aConfig, &( cPref + 'LOCPAD' ) )						// [26] - Indica um ID de armazém padrão (NNR) para compras quando o armazém utilizado pela empresa for diferente do armazém padrão do produto
		endif

		if ( cAliCfg )->( FieldPos( cAliCfg + '_TPDOC' ) ) > 0
			aAdd( aConfig, iif( Empty( &( cPref + 'TPDOC' ) ), '1', &( cPref + 'TPDOC' ) ) )	// [27] - Indica o tipo de documento que será gerado no ato do fechamento do carrinho
		else
			aAdd( aConfig, '1' )
		endif

		if ( cAliCfg )->( FieldPos( cAliCfg + '_MDPED' ) ) > 0
			aAdd( aConfig, iif( Empty( &( cPref + 'MDPED' ) ), 'N', &( cPref + 'MDPED' ) ) )	// [28] - Indica qual modelo do relatório de pedido de compras a ser utilizado N=Normal ou C=Customizado
		else
			aAdd( aConfig, 'N' )		// N=Normal ou C=Custom
		endif

		if ( cAliCfg )->( FieldPos( cAliCfg + '_CMT' ) ) > 0
			aAdd( aConfig, iif( Empty( &( cPref + 'CMT' ) ), 'S', &( cPref + 'CMT' ) ) )		// [29] - Indica se ativa ou não a função Continuar mais tarde...
		else
			aAdd( aConfig, 'S' )		// S=Sim ou N=Não
		endif

        if ( cAliCfg )->( FieldPos( cAliCfg + '_TRFFIL' ) ) > 0
            aAdd( aConfig, iif( Empty( &( cPref + 'TRFFIL' ) ), 'N', &( cPref + 'TRFFIL' ) ) )		// [30] - Indica se ativa ou não a função Transferência de Filial
        else
            aAdd( aConfig, 'N' )		// S=Sim ou N=Não
        endif

        if ( cAliCfg )->( FieldPos( cAliCfg + '_CONSLT' ) ) > 0 .and. ! Empty( &( cPref + 'CONSLT' ) )
            aAdd( aConfig, &( cPref + 'CONSLT' ) )		// [31] - Indica se considera o lead time do fornecedor na previsão de demanda de compra da análise reversa
        else
            aAdd( aConfig, 'N' )		// S=Sim ou N=Não
        endif

        if ( cAliCfg )->( FieldPos( cAliCfg + '_ULTORI' ) ) > 0 .and. ! Empty( &( cPref + 'ULTORI' ) )
            aAdd( aConfig, &( cPref + 'ULTORI' ) )		// [32] - Origem do último preço: 1=Última Nota de Entrada ou 2=Último Pedido de Compra
        else
            aAdd( aConfig, '1' )		// 1=Última Nota de Entrada (default) ou 2=Último Pedido de Compra
        endif
        if ( cAliCfg )->( FieldPos( cAliCfg + '_MODNEC' ) ) > 0 .and. ! Empty( &( cPref + 'MODNEC' ) )
            aAdd( aConfig, &( cPref + 'MODNEC' ) )		// [33] - Modo de cálculo multi-filial: 1=Individual por Filial ou 2=Pool/Consolidado
        else
            aAdd( aConfig, '1' )		// 1=Individual por Filial (default) ou 2=Pool/Consolidado
        endif

		// Ajusta quantidade de dias de análise de giro conforme quantidade de tempo em que a unidade iniciou suas operações
		// Exemplo: de nada adianta informar 180 dias de análise de giro, se a unidade tem apenas 30 dias de operação
		aConfig[14] := checkIniOper( aConfig[14], aConfig[15] )
		
	Elseif !lAuto
		If Aviso( 'Criar configurações?','Os parâmetros internos do painel de compras ainda não foram configurados, deseja configurá-los agora?', {'Sim','Deixa pra lá'}, 3 ) == 1
			
			cCadastro := "Parâmetros do painel de compras"
			if AxInclui( cAliCfg, 0, 3 ) == 1
				aConfig := U_JSGETCFG( .F. /*lAuto*/ )
			EndIf
		EndIf
	EndIf

	// Fecha o if/else externo (fluxo migrado x legado) iniciado no início da função
	endif
	
	RestArea( aArea )
return aConfig

/*/{Protheus.doc} checkIniOper
Função para checar data de início das operações de venda da unidade
@type function
@version 12.1.2410
@author Jean Carlos Pandolfo Saggin
@since 21/01/2026
@param nDias, numeric, quantidade de dias configurado para análise de giro dos produtos
@param cTpDias, character, tipo de período (U-Uteis ou C-Corridos)
@return numeric, nRightDays
/*/
static function checkIniOper( nDias, cTpDias )
	
	local nRightDays := nDias
	local cQuery     := ""
	local cTemp      := "" as character
	local nDUteis    := 0 as numeric
	local nAux       := 0 as numeric
	
	// Query para leitura da primeira nota de saída da unidade
	cQuery := "SELECT MIN(D2.D2_EMISSAO) FIRST_DATE FROM "+ RetSqlName( 'SD2' ) +" D2 "
	cQuery += "WHERE D2.D2_FILIAL  = '"+ FWxFilial( 'SD2' ) +"' "
	cQuery += "  AND D2.D2_TIPO    = 'N' "
	cQuery += "  AND D2.D_E_L_E_T_ = ' ' "
	cTemp := MpSysOpenQuery( cQuery )
	TcSetField( cTemp, 'FIRST_DATE' , 'D' )

	DBSelectArea( cTemp )
	if cTpDias == 'C'		// Corridos
		nRightDays := iif( ( Date() - ( cTemp )->FIRST_DATE ) + 1 < nDias, ( Date() - ( cTemp )->FIRST_DATE ) + 1, nDias )	
	elseif cTpDias == 'U'
		nDUteus := 0
		nAux    := 0
		while nDUteis < nDias .or. (Date() - (nAux-1)) < ( cTemp )->FIRST_DATE
			nDUteis := DateWorkDay( Date() - nAux, Date(), .T. /* lSaturday */, .F. /* lSunday */, .F. /* lHoliday */ )
			nAux++
		end
		nRightDays := iif( nDUteis < nDias, nDUteis, nDias )
	endif
	( cTemp )->( DBCloseArea() )

	// Exibe mensagem no conout quando quantidade de dias pra análise de giro for alterada em virtude da data de início das operações
	if nDias != nRightDays
		if isInCallStack( 'fManPar' )
			MsgAlert( 'A quantidade de dias de análise de giro informada foi de ['+ cValToChar( nDias ) +;
					'] dias, no entanto o sistema considerará apenas ['+ cValToChar( nRightDays ) +;
					'] dias devido a data de início das operações', 'A T E N Ç A O !' )
		else
			ConOut( 'GMPAICOM - Dias de análise de giro alterada de ['+ cValToChar( nDias ) +'] para ['+ cValToChar( nRightDays ) +'] dias' )
		endif
	endif

return nRightDays

/*/{Protheus.doc} U_JSMAINFD
Retorna os campos do grid principal de produtos
@type function
@version 12.1.2510
@author Jean Carlos Pandolfo Saggin
@since 12/05/2026
@return array, aFields
/*/
user function JSMAINFD()
    
    local aFields := {"B1_COD",;
                      "B1_DESC",;
                      "B1_TIPO",;
                      "B1_UM",;
                      "NECCOMP",;
                      "ORIGCALC",;
                      "QTDBLOQ",;
                      "PRCNEGOC",;
                      "ULTPRECO",;
                      "PRCVEN",;
                      "CONSMED",;
                      "DURACAO",;
                      "DURAPRV",;
                      "ESTOQUE",;
                      "EMPENHO",;
                      "QTDSOL",;
                      "QTDCOMP",;
                      "ORDPROD",;
                      "LEADTIME",;
                      "TPLDTIME",;
                      "PREVENT",;
                      "ULTENT",;
                      "QTDULT",;
                      "B1_LM",;
                      "B1_QE",;
                      "B1_LE",;
                      "B1_EMIN",;
                      "B1_EMAX",;
                      "A5_FORNECE",;
                      "A5_LOJA",;
                      "A5_CODPRF";
                      }
    
    local aAlter := {"NECCOMP",;
                    "QTDBLOQ",;
                    "PRCNEGOC",;
                    "B1_LM",;
                    "B1_QE",;
                    "B1_LE",;
                    "A5_FORNECE",;
                    "B1_UM",;
                    "LEADTIME",;
                    "B1_DESC",;
                    "B1_EMIN",;
                    "B1_EMAX",;
                    "PRCVEN",;
                    "A5_CODPRF";
                    }

return { aFields, aAlter }

/*/{Protheus.doc} JSISPA
Verifica se o produto é do tipo PA ou se o mesmo possui estrutura de produção
@type function
@version 12.1.2510
@author Jean Carlos Pandolfo Saggin
@since 10/05/2026
@param cProduct, character, código do produto para checar se o mesmo é um PA ou produto a ser produzido
@return logical, lIsPA
/*/
user function JSISPA( cProduct )
	
	local aArea := getArea()
	local lIsPA := .F. as logical

	DBSelectArea( 'SG1' )
	SG1->( DBSetOrder( 1 ) )    // G1_FILIAL + G1_COMP + G1_COD
	lIsPA := SG1->( DBSeek( FWxFilial( 'SG1' ) + cProduct ) )

	restArea( aArea )
return lIsPA

/*/{Protheus.doc} JSINCOP
Job para inclusão das OPs através da função StartJob
@type function
@version 12.1.2510
@author Jean Carlos Pandolfo Saggin
@since 21/05/2026
@param aOrdPrd, array, vetor contendo dados da OP a ser inserida
@param cEmp, character, código da empresa em que o JOB deverá se conectar para incluir a OP
@param cFil, character, código da filial em que o JOB deverá se conectar para incluir a OP
@return array, aReturn
/*/
user function JSINCOP( aOrdPrd, cEmp, cFil )

    local cOP   := "" as character
    local aAux  := {} as array
    local cErro := "" as character

    ConOut( 'Iniciando JOB de inclusao de OP...' )
    ConOut( 'Conectando à empresa '+ cEmp +' e filial '+ cFil +'...' )

    RpcClearEnv()
    RPCSetType( 3 )
    PREPARE ENVIRONMENT EMPRESA cEmp FILIAL cFil MODULO "PCP"
    ConOut( 'Conectado com sucesso!' )

    ConOut( 'Gerando OP...' )
    aAux  := U_JSOPAUTO( aOrdPrd )
    cOP   := aAux[1]
    cErro := aAux[2]

    RESET ENVIRONMENT
    ConOut( 'Fim do Job' )

return { cOP, cErro }

/*/{Protheus.doc} JSOPAUTO
Função para manutenção da OP através de execauto
@type function
@version 12.1.2510
@author Jean Carlos Pandolfo Saggin
@since 21/05/2026
@param aOrdPrd, array, vetor de dados a serem alterados/incluídos na OP
@return array, aReturn[1]: cOP, aReturn[2]: cError
/*/
user function JSOPAUTO( aOrdPrd )

    local nOpc    := 3
    local cErro   := "" as character
    local cOldFun := FunName()

    Private lMsErroAuto := .F.
    
    lMsErroAuto := .F.
    SetFunName( 'MATA650' )
    MSExecAuto({|x,Y| Mata650(x,Y)},aOrdPrd,nOpc)
    cOP := SC2->C2_NUM
    SetFunName( cOldFun )

    if lMsErroAuto
        cErro := MostraErro()
        cOP   := Space( TAMSX3( 'C2_NUM' )[1] ) 
    endif

return { cOP, cErro }

/*/{Protheus.doc} JSLDPREF
Função para leitura das preferências de tamanho de campos do usuário
@type function
@version 12.1.2510
@author Visualize - Software e Inovação
@since 08/06/2026
@return object, oPrefs
/*/
user function JSLDPREF()
    local oPrefs := JsonObject():New()
    local cResult := Nil
    local oFile  as object
    if file( U_JSPATHSV(2) )
        oFile  := FWFileReader():New( U_JSPATHSV(2) )
        if oFile:Open()
            cResult := oPrefs:FromJson( oFile:FullRead() )
            if ValType( cResult ) != 'U'
                oPrefs := JsonObject():New()
                hlp( 'JSLDPREF',;
                     cResult,;
                     'Falha acorrida ao carregar as preferências do usuário. Solicite apoio técnico e tente novamente.' )
            endif
            oFile:Close()
        endif
    endif
return oPrefs

/*/{Protheus.doc} JSPATHSV
FUnção para retornar o path completo onde o sistema deve verificar se existe algum processo em andamento que possa ser restaurado.
@type function
@version 12.1.2410
@author Jean Carlos Pandolfo Saggin
@since 18/09/2025
@return character, cFullPath
/*/
user function JSPATHSV( nOption )
	
	local cFullPath := "" as character
	
	default nOption := 1	// 1-Carrinho ou 2-Preferências do usuário ou 3-Layout do relatório do pedido de compra

	if !ExistDir( '/gmpaicom/' )
		MakeDir( '/gmpaicom' )
		if !ExistDir( '/gmpaicom/' )
			hlp( 'NO_DIRECTORY',;
				 'Diretório /gmpaicom/ não existe dentro da raiz do sistema e não foi possível criá-la',;
				 'Sem o diretório de restauração de processos em andamento, não será possível utilizar a funcionalidade. Verifique com a equipe técnica responsável.' )
			return cFullPath
		endif
	endif
	if nOption == 1			// Carrinho de compras, filtro, filiais selecionadas
		cFullPath := '/gmpaicom/'+ cEmpAnt +'_'+ cFilAnt +'_'+ RetCodUsr() +'.json'
	elseif nOption == 2		// Preferências do usuário
		cFullPath := '/gmpaicom/'+ RetCodUsr() +'_pref.json'
	elseif nOption == 3		// Layout configurável do relatório de pedido de compra (único por ambiente)
		cFullPath := '/gmpaicom/jsrlpdco.conf'
	endif
return cFullPath


/*/{Protheus.doc} JSPREFSV
Função responsável pela checagem e por salvar as configurações que são específicas do usuário
@type function
@version 12.1.2510
@author Visualize - Software e Inovação
@since 08/06/2026
@param aAtual, array, Header da grid de produtos editada pelo usuário
@param oPrefs, object, objeto contendo as preferências do usuário carregadas na inicialização do sistema
@return logical, lSuccess
/*/
user function JSPREFSV( aAtual, oPrefs )
    
    local lSuccess := .F. as logical
    local oCol     as object
    local nCol     := 0 as numeric
    local nPos     := 0 as numeric
    local lEnd     := .F. as logical
    local cResult  := "" as character
    
    if Type( 'oBrwPro' ) == 'O'
        
        while !lEnd 
            nCol++
            oCol := oBrwPro:GetColumn( nCol )
            if ValType( oCol ) == 'O'
                // Verifica posição do campo por meio do ID e guarda a posição do campo no vetor
                nPos := aScan( aAtual, {|x| AllTrim(x[17]) == AllTrim(oCol:GetID()) } )
                if nPos > 0 .and. ! aAtual[nPos][len(aAtual[nPos])] == U_JSDEFSIZ( oCol:GetId(), oPrefs )[1]
                    oPrefs[oCol:GetID()] := aAtual[nPos][len(aAtual[nPos])]
                    oCol:SetSize( aAtual[nPos][len(aAtual[nPos])] * SIZE_FIELD )
                    lSuccess := .T.
                endif
                // Verifica se o título da coluna foi alterado em relação ao original (backup gravado em len(x)-1)
                if nPos > 0 .and. ! AllTrim( aAtual[nPos][01] ) == AllTrim( aAtual[nPos][ len(aAtual[nPos])-1 ] )
                    oPrefs[oCol:GetID()+"_TIT"] := aAtual[nPos][01]
                    oCol:SetTitle( aAtual[nPos][01] )
                    lSuccess := .T.
                endif
            else
                lEnd := .T.
            endif
        end

        // Guarda o arquivo no diretório do usuário
        if lSuccess
            oBrwPro:UpdateBrowse()
            cResult := oPrefs:toJsonFile( U_JSPATHSV(2) )
            lSuccess := ! ValType( cResult ) == 'C'
            if ! lSuccess
                hlp( 'NO_SAVE',;
                    'Não foi possível salvar os dados do processo em andamento no arquivo de restauração',;
                    'Falha: '+ cResult )
            endif
        else
            hlp( 'NO_CHANGE',;
                'Não foram identificadas alterações para que o sistema possa salvar nas preferências do seu usuário',;
                'Altere o tamanho de ao menos um campo para que possamos prosseguir' )
        endif
    endif

return oPrefs
