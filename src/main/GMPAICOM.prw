#include 'totvs.ch'
#include 'topconn.ch'
#include 'hbutton.ch'
#include 'rwmake.ch'
#include 'tbiconn.ch'
#include 'tbicode.ch'
#include 'fwmvcdef.ch'

#define CEOL CHR( 13 ) + CHR( 10 )				// ENTER
#define NPERCSUP 310/MsAdvSize()[6]				// Percentual da tela que a área superior deve ocupar (cáculo para tonar o tamanho fixo)        
#define CSEPARA "|"								// CARACTERE UTILIZADO COMO SEPARADOR DO CONTEUDO DA FORMULA
#define DIAS_LT_FOR 365							// Quantidade de dias para análise do prazo médio de entrega do produto para o fornecedor padrão
#define LG_CRITICO "BR_VERMELHO"				// Legenda de itens críticos
#define LG_ALTO    "BR_LARANJA"					// Legenda de itens de alto giro
#define LG_MEDIO   "BR_AMARELO"					// Legenda para itens de giro mediano
#define LG_BAIXO   "BR_CINZA"					// Legenda para itens de baixo giro
#define LG_SEMGIRO "BR_BRANCO"					// Legenda para itens considerados sem giro
#define LG_SOLICIT "BR_VIOLETA"					// Legenda para itens obtidos por solicitação
#define LBL_TOP	   .T.							// Posição do label de topo
#define LG_OBS     "notificacao.png"			// Legenda para itens com observação preenchida
#define LG_NO_OBS  "white.bmp" 					// Legenda para itens sem observação preenchida
#define ROT_LARG   5								// Largura das colunas de rótulo (imagens rotulo_<cor>.png de 32 x 15 pixels)
#define ULT_LOTE   500								// Códigos de produto por consulta na leitura da data da última entrada (ultEntPrd)
#define SIZE_FIELD 0.5							// Proporção em relação ao tamanho real dos campos em relação ao espaço que deve utilizar na tela da grid de produtos
 
// Cache da formula do perfil de calculo (fCalNec), por cPerfil - static de escopo de arquivo
// para funcionar independente do caminho de chamada (GMINDPRO via schedule, tela GMPAICOM,
// JSCALNEC/fGrpCalNec via analise reversa), sem depender de propagacao de variavel Private
// pela pilha de execucao do chamador (uma Private so existe se o CHAMADOR a declarou)
Static hFormula

// Origem do estoque mínimo/máximo de cada produto por filial (indicador SBZ da filial ou cadastro SB1), para que a
// consolidação das filiais selecionadas some cada registro uma única vez - montado a cada carga da grid (mmMapOri)
Static hOriMM

/*/{Protheus.doc} GMPAICOM
Rotina para gestão de compras, elaboração inteligente de pedidos e acompanhamento de carteira de fornecedores
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 7/9/2019
/*/
User Function GMPAICOM()
                       
	Local oCboAna as object
	local oCboFil as object
	Local oFntTxt := TFont():New("Tahoma",,015,,.F.,,,,,.F.,.T.)
	Local oFntCbo := TFont():New("Arial",,014,,.F.,,,,,.F.,.F.)
	Local oGetQtd
	Local oWinDash
	local oWinPro
	Local oWinPar
	Local oGrpPro
	Local oLblPrj
	Local aSize    := MsAdvSize()
	Local nVer     := aSize[06]/2
	Local nHor     := aSize[05]/2
	Local aCboAna  := {"1=Diário","2=Semanal","3=Mensal","4=Misto"}
	Local aCabFor  := {}															// Cabeçalho do browse do grid de fornecedores
	Local aStrFor  := {} 
	Local oGir001, oGir002, oGir003, oGir004, oGir005/* , oGir006 */ := Nil
	local aFields  := U_JSMAINFD()[1]												// Campos a serem exibidos no grid de produtos
	Local aAlter   := U_JSMAINFD()[2]												// Campos editáveis no grid de produtos
	Local oPanAna  := Nil
	local oAliFor  as object
	Local oGroup1  as object
	local oWinFor  as object
	local oWinPcp  as object 
	local oLblPer  as object
	local lCanClose := .F. as logical
	local bok      := {|| procCar(), iif( ValType( oDash ) == 'O', oDash:Destroy(), Nil ), oDlgCom:End() }
	local bCancel  := {|| lCanClose := closeVld(),;
						   iif( lCanClose .and. ValType( oDash ) == 'O', oDash:Destroy(), Nil ),;
						   iif( lCanClose, oDlgCom:End(), Nil ) }
	local aButtons := {} as array
	local oBmpCri, oBmpAlt, oBmpMed, oBmpBai, oBmpSem/* , oBmpSol */ := nil
	local oRadMenu as object
	local oBtnFil  as object
	local aRadMenu := { "Todos os produtos", "Apenas sugestões de compra", "Apenas risco de ruptura", "Apenas produtos no carrinho" }
	local oLine    as object
	local cFileWF  := "" as character
	local aAuxHea  := doHeadCar()
	local oData     := JsonObject():New()
	local aData     := {'Período','Quantidade'} as array
	local oImgPCP   as object
	local nSizePCP  := 0 as numeric
	local nSizeFor  := 0 as numeric
	local nSizeFil  := 0 as numeric
	local nSizeDsh  := 0 as numeric
	local oPAs      as object
	local nPAs      := 0 as numeric
	local nRot      := 0 as numeric
	local nRotCol   := 0 as numeric
	local oTahoma   := TFont():New( "Tahoma",,-10,,.F.,,,,,.F.,.F. )
	
	Private aHeaPro   := {}
	Private aHeaSol   := {} as array
	Private _nQtBlq   := 0 as numeric
	Private _aMMAnt   := {} as array		// Estoque mínimo/máximo da célula antes da edição na grid: { produto, campo, valor } (U_PCOMPRE)
	Private aHeaCar   := aClone( aAuxHea[1] )		// Header do grid do carrinho de compras
	Private aAltCar   := aClone( aAuxHea[2] )		// Campos editáveis do carrinho de compras
	Private aCarFil   := {} as array
	Private aCboFil   := getCboFil()
	Private _cFilPrd  := "" as character
	Private _aTypes   := {} as array
	Private nRadMenu  := 1 as numeric 										// Exibir apenas produtos com necessidade de compra
	Private cZB6      := AllTrim( SuperGetMv( 'MV_X_PNC04',,"" ) )			// Alias da tabela ZB6 no ambiente do cliente
	Private cZB3      := "PNC_PROD_"+ cEmpAnt			// Nome fixo da tabela de índices por produto (fora do dicionário)
	Private cPerfil   := "" as character
	Private oCboPer    as object			// Combo do perfil de cálculo da análise (Filtros e Parâmetros)
	Private cMarca    := GetMark()
	Private oLblDia   := Nil
	Private nGetQtd   := 0
	Private cCboAna   := '1' 
	Private cCboFil   := 'YY'
	Private cCboExi   := 'Z..A'
	Private cCboOrd   := ""
	Private oDias     := Nil
	Private aCarCom   := {}															// Dados dos produtos no carrinho de compras
	Private cMark     := GetMark()
	Private lGir001   := lGir002 := lGir003 := lGir004 := lGir005 := /* lGir006 := */ .T.
	Private oDlgCom   := Nil
	Private oLayer    as object
	Private cLastRun  := "" as character
	Private cLastRev  := "" as character												// Data/hora do último cálculo reverso (PNC_RVCALC), atualizado a cada refresh da tela
	Private oBrwFor   := Nil
	Private aColPro   := {}
	Private oBrwPro   := Nil
	Private aSelFor   := {}															// Fornecedores com check-box marcado
	Private nPosPrd   := 0
	Private nPosOrd   := 0 as numeric
	Private nPosDes   := 0
	Private nPosLtM   := 0  
	Private nPosUnM   := 0 
	Private nPosChk   := 0
	Private nPosFor   := 0
	Private nPosLoj   := 0
	Private nPosCPF   := 0 as numeric				// Posicao do codigo do produto no fornecedor (A5_CODPRF)
	Private nPosBlq   := 0
	Private nPosNec   := 0
	Private nPosOri   := 0
	Private nPosNeg   := 0
	Private nPosUlt   := 0
	Private nPosCon   := 0 
	Private nPosEMi   := 0 as numeric
	Private nPosEMx   := 0 as numeric
	Private nPosPVe   := 0 as numeric
	Private nPosDur   := 0 
	Private nPosEmE   := 0 
	Private nPosVen   := 0 
	Private nPosSol   := 0 as numeric
	Private nPosQtd   := 0 
	Private nPosLdT   := 0 
	Private nPosTLT   := 0 as numeric
	Private nPosPrv   := 0
	Private nPosUEn   := 0														// Data da última entrada de compra (ULTENT)
	Private nPosQUE   := 0														// Quantidade da última entrada de compra (QTDULT)
	Private aConfig   := {}															// Guarda configurações da rotina para uso durante a execução
	Private nSpinBx   := 0
	Private nPosInc   := 0 as numeric
	Private nPosTip   := 0 as numeric
	Private oLblAna   := Nil
	Private oDash     := Nil
	Private aEvePen   := {}															// Vetor para guardar eventos pendentes de serem resolvidos
	Private nPosQtE   := 0 as numeric				
	Private nPosLtE   := 0 as numeric
	Private nMVPNC11  := SuperGetMv( 'MV_X_PNC11',,1 )					// Tipo de Análise (1=Pelo Fornecedor Padrão ou 2=Pelo Produto)
	Private _aFil     := { cFilAnt } as array
	Private _aProdFil := {} as array
	Private cFdGroup  := AllTrim( SuperGetMv( 'MV_X_PNC13',, 'B1_GRUPO' ) )
	Private _aFilters := { Space(200),;
						   Space(200),; 
						   Space(TAMSX3('A2_COD')[1]),;
						   Space(TAMSX3(cFdGroup)[1]),;
						   Space(TAMSX3('B1_COD')[1]),;
						   Space(TAMSX3('A2_LOJA')[1]),;
						   iif( SB1->( FieldPos( 'B1_XGPTP' ) ) > 0, Space(TAMSX3('B1_XGPTP')[1]), Nil ),;
						   .F. /* lCancel */ }

	Private cAIWhere   := "" as character			// Expressão de filtro gerada pela IA (U_JSAIFLT), aplicada por U_JSQRYINF
	Private cAITexto   := "" as character			// Descrição do filtro digitada pelo usuário no modo IA (MV_X_PNC21)
	Private aFilRot    := { .T., {}, .T. } as array	// Filtro por rótulos: { lTodos, aIDs, lSemRotulo } (rotFiltro)
	Private oRotMap    := JsonObject():New() as object	// Cores dos rótulos por produto, exibidas nas colunas de status da grid (rotLoad)
	Private lCrescente := .T. as logical
	Private nLastCol   := 0 as numeric 
	Private aFullPro   := {} as array
	Private _cPedSol   := "" as character
	private aPEPNC05   := {} as array
	private oRestore   as object
	private lFilFirst  := .T. as logical
	Private oBtnOPs    as object
	Private aHdrPAs    := U_JSHDRPA()
	Private oUsrPref   := JsonObject():New() as object		// Preferências do usuário: tamanho/título das colunas e filiais da análise
	Private lEntCen    := ( AllTrim( SuperGetMv( 'MV_X_PNC23',, '1' ) ) == '2' ) as logical	// Compra multi-filial com entrega centralizada na filial corrente (MV_X_PNC23)
	Private cAvEntCen  := "" as character		// Filiais e modo de cálculo já avisados sobre a entrega centralizada com cálculo individual (avEntCen)
	Private lSSWeb     := AllTrim( SuperGetMv( 'MV_X_PNC24',, '1' ) ) == '2' as logical	// Nova interface do painel (Opção A - Cockpit): MV_X_PNC24 = 2

	oTahoma:nWidth := 10

	// Inicializa um Json com um vetor vazio
	oData:Set(aData)

	// Atualiza variável que indica se a conexão com supabase está ativa
	lSupabase := U_JSGLBPAR( .T. /* lCheck */ )
	if ! lSupabase
		Return Nil
	endif

	// Exibe a Central de Notificações (comunicados direcionados ao usuário/empresa/versão)
	U_JSNOTIFY()

	// Valida existência da tabela de índices por produto (fora do dicionário de dados)
	if ! TCCanOpen( cZB3 )
		Hlp( 'PNC_PROD',;
			 'Tabela de índices por produto ('+ cZB3 +') ainda não foi criada ou está desatualizada!',;
			 'Acesse o assistente de configuração (U_JSGLBPAR), avance até a etapa Dicionário de Dados e conclua para criar/atualizar a estrutura' )
		return nil
	endif

	//Checa configuração do alias da tabela de produtos a serem descontinuados.
	// if ! GetMv( 'MV_X_PNC04', .T. ) .or. Empty( cZB6 )
	// 	Hlp( 'MV_X_PNC04',;
	// 		'Parâmetro interno que define alias da tabela de produtos descontinuados inexistente ou não configurado',;
	// 		'Verifique e configure o parâmetro MV_X_PNC04 através do módulo configurador do sistema.')
	// 	return Nil
	// endif

	// Perfis de cálculo (tabela interna PNC_PERFIL_<empresa>, única para a empresa): na primeira utilização migra os
	// perfis do cadastro antigo do dicionário e garante o perfil padrão, com a fórmula do MV_X_PNC01
	if ! U_JSPFLCHK()
		Return Nil
	endif

	// Inicializa com o perfil de cálculo default da rotina
	cPerfil := U_JSPFLDEF()

	// Checa configuração de envio de e-mail para fornecedor
	if AllTrim( SuperGetMv( 'MV_ENVPED' ) ) $ "1|2"
		cFileWF := "/samples/wf/mata120_mail001.html"
		if !File( cFileWF )
			
			// Checa estrutura de diretórios antes de criar o arquivo
			if ! ExistDir( '/samples' )
				makeDir( '/samples' )
			endif
			if ! ExistDir( '/samples/wf' )
				makeDir( '/samples/wf' )
			endif

			// Tenta criar o arquivo base do workflow e já retorna se ele existe
			if ! writeWF( cFileWF )

				hlp( 'WF FORNECEDOR',;
					 'O arquivo base para disparo de e-Mail ao fornecedor não se encontra na pasta',;
					 'O arquivo '+ cFileWF +' é necessário para que o sistema consiga realizar o processamento sem falhas. '+;
					 'Providencie o arquivo, disponibilize-o no diretório e tente novamente, ou desabilite o envio de e-mail automático '+;
					 'através do parâmetro interno MV_ENVPED alterando seu conteúdo para 0 (zero)' )
				Return Nil
			endif
		endif
	endif
	
	// Carrega definições de preferências do usuário
	oUsrPref := U_JSLDPREF()
	// Filiais escolhidas pelo usuário na última análise nesta empresa/filial (preferências), já pré-selecionadas
	_aFil := filPrefLd( oUsrPref )

	// Define hotkeys da rotina (na nova interface os atalhos são tratados pela própria página)
	if ! lSSWeb
		SetKey( K_ALT_X, {|| fMarkPro() } )
		Setkey( K_ALT_F11, {|| U_JSGLBPAR( .F. ) } )
		SetKey( VK_F4, {|| Processa( {|| U_JSSUPPLY( /* lForce */ ) }, 'Aguarde!','Analisando dados do MRP...' ) } )
		SetKey( VK_F5, {|| Processa( {|lEnd| fLoadInf(,,@lEnd) }, 'Aguarde!','Analisando dados do MRP...', .T. ) } )
		SetKey( VK_F12, {|| fManPar(), aConfig := U_JSGETCFG( .F. /*lAuto*/ ) } )
		SetKey( VK_F7, {|| rotProd() } )								// Rótulos do produto posicionado (JSROTULO)
		SetKey( K_CTRL_F11, {|| U_JSNOTREG() } )
		SetKey( VK_F6, {|| iif( len( aColPro ) > 0, entryDocs( aColPro[ oBrwPro:nAt ][nPosPrd] ), Nil ),;
						   priceCheck( aColPro[ oBrwPro:nAt ][nPosPrd] ),;
						   oBrwPro:LineRefresh() } )
	endif

	aStrFor := {}
	aAdd( aStrFor, { "A2_COD"    , "C", TAMSX3( "A2_COD"     )[01], TAMSX3( "A2_COD"     )[02] } )
	aAdd( aStrFor, { "A2_LOJA"   , "C", TAMSX3( "A2_LOJA"    )[01], TAMSX3( "A2_LOJA"    )[02] } )
	aAdd( aStrFor, { "A2_NOME"   , "C", TAMSX3( "A2_NOME"    )[01], TAMSX3( "A2_NOME"    )[02] } )
	aAdd( aStrFor, { "A2_NREDUZ" , "C", TAMSX3( "A2_NREDUZ"  )[01], TAMSX3( "A2_NREDUZ"  )[02] } )
	aAdd( aStrFor, { "A2_EMAIL"  , "C", TAMSX3( "A2_EMAIL"   )[01], TAMSX3( "A2_EMAIL"   )[02] } )
	aAdd( aStrFor, { "LEADTIME"  , "N", 05, 00 } )
	aAdd( aStrFor, { "A2_X_LTIME", "N", 03, 00 } )
	// aAdd( aStrFor, { "PEDIDO"    , "C", 01, 00 } )
	aAdd( aStrFor, { "ITEMS"     , "N", 09, 00 } )
	
	oAliFor := FWTemporaryTable():New( 'FORTMP', aStrFor )
	oAliFor:AddIndex( '01', {'A2_NOME'})
	oAliFor:AddIndex( '02', {'A2_COD','A2_LOJA' } )
	oAliFor:Create()
	
	// Cabeçalho do grid que vai exibir os dados
	aCabFor := {} 
	aAdd( aCabFor, { 'Razão Social', {|| Trim( FORTMP->A2_NOME    ) }, 'C', '@!', 1, 20, 00 } )
	aAdd( aCabFor, { 'Qt.Itens'    , {|| FORTMP->ITEMS }, 'N', '@E 999,999', 2, 06, 00 } )
	aAdd( aCabFor, { 'L.T.(C)'     , {|| FORTMP->LEADTIME           }, 'N', '@E 9,999', 2, 05, 00 } )
	aAdd( aCabFor, { 'L.T.(I)'     , {|| RetField('SA2',1,FWxFilial("SA2") + FORTMP->A2_COD + FORTMP->A2_LOJA, "A2_X_LTIME" )},;
		 'N', '@E 999', 2, 03, 00, .T. /* lCanEdit */, {|| A2LTMCHG() }, Nil, Nil, 'FORTMP->A2_X_LTIME' } )

	// Cria o alias temporário das PAs
	oPAs := U_JSALIPA( aHdrPAs )
	
	// Ponto de entrada para adição de campos customizados ao grid
	if ExistBlock( 'PEPNC05' )
		aPEPNC05 := ExecBlock( 'PEPNC05', .F., .F., { aFields, 1 } )
		if ValType( aPEPNC05 ) == 'A' .and. len( aPEPNC05 ) > 0
			aEval( aPEPNC05, {|x| aAdd( aFields, x ) } )
		endif
	endif

	// Se o campo customizado existe na estrutura do cliente, adiciona ao vetor de campos que permitem edição
	if SB1->(  FieldPos( 'B1_XGPTP' ) ) > 0
		aAdd( aAlter, "B1_XGPTP" )
	endif
	aHeaPro := U_JSCOLPRO( aFields, aAlter, oUsrPref )					
	// Guarda o posicionamento dos campos para posteriormente utilizá-los ao longo do fonte
	nPosPrd := gtMain("B1_COD")
	nPosDes := gtMain("B1_DESC")
	nPosTip := gtMain("B1_TIPO")
	nPosUnM := gtMain("B1_UM")
	nPosLtM := gtMain("B1_LM")
	nPosFor := gtMain("A5_FORNECE")
	nPosLoj := gtMain("A5_LOJA")
	nPosCPF := gtMain("A5_CODPRF")
	nPosNec := gtMain("NECCOMP")
	nPosOri := gtMain("ORIGCALC")
	nPosNeg := gtMain("PRCNEGOC")
	nPosUlt := gtMain("ULTPRECO")
	nPosCon := gtMain("CONSMED")
	nPosDur := gtMain("DURACAO")
	nPosDuP := gtMain("DURAPRV")
	nPosEmE := gtMain("ESTOQUE")
	nPosVen := gtMain("EMPENHO")
	nPosSol := gtMain("QTDSOL")
	nPosQtd := gtMain("QTDCOMP")
	nPosPrv := gtMain("PREVENT")
	nPosUEn := gtMain("ULTENT")
	nPosQUE := gtMain("QTDULT")
	nPosLdT := gtMain("LEADTIME")
	nPosTLT := gtMain("TPLDTIME")		// Tipo do Lead-Time (C=Calculado P=Produto ou F=Fornecedor)
	nPosBlq := gtMain("QTDBLOQ")
	nPosQtE := gtMain("B1_QE")
	nPosLtE := gtMain("B1_LE")
	nPosEMi := gtMain("B1_EMIN")
	nPosEMx := gtMain("B1_EMAX")
	nPosPVe := gtMain("PRCVEN")
	nPosOrd := gtMain("ORDPROD")
	nPosInc := 1
	nPosChk := 2
	
	// Realiza leitura das preferências da rotina
	Processa( {|| aConfig := U_JSGETCFG(.F. /* lAuto */) }, 'Aguarde!','Lendo configurações da rotina...' )
	if Len( aConfig ) == 0 
		MsgStop( 'As configurações internas do SmartSupply ainda não foram cadastradas para esta filial ou não puderam ser lidas. '+;
				 'Acesse novamente a rotina e confirme a criação das configurações quando solicitado.', 'Configurações internas' )
		Return ( Nil )
	EndIf

	// Abre e indexa a tabela de índices por produto (fora do dicionário) uma única vez para toda a
	// sessão do painel - openZB3() é idempotente, então as demais funções que usam (cZB3)->(...)
	// (inclusive as chamadas a partir de botões/eventos da grid) podem chamá-la novamente sem risco
	if ! openZB3()
		Hlp( 'PNC_PROD',;
		     'Tabela de índices por produto ('+ cZB3 +') ainda não foi criada ou está desatualizada!',;
		     'Acesse o assistente de configuração (Alt+F11), avance até a etapa Dicionário de Dados e conclua para criar/atualizar a estrutura' )
		Return ( Nil )
	endif

	// Inicializa variáveis do workspace
	nSpinBx  := aConfig[01]			// Pré-definição dias de estoque
	lGir001  := aConfig[02]			// Pré-definição itens críticos
	lGir002  := aConfig[03]			// Pré-definição itens alto giro
	lGir003  := aConfig[04]			// Pré-definição itens médio giro
	lGir004  := aConfig[05]			// Pré-definição itens baixo giro
	lGir005  := aConfig[06]			// Pré-definições itens sem giro
	cCboAna  := aConfig[08]			// Pré-definições tipo de análise de sazonalidade
	nGetQtd  := aConfig[09]			// Pré-definições da qtde de períodos analisados

	// Atualiza apenas na primeira vez
	if Empty( _cPedSol )
		_cPedSol := aConfig[27]			// Tipo de documento a ser gerado no fechamento do carrinho 1-Pedido 2-Solicitação ou 3-Usuário Escolhe
	endif
	
	// Filtros de tipos de produtos "padrões" definidos nas configurações
	_aFilters[2] := PADR(aConfig[21],200,' ')		// pré-definições dos tipos de produtos a serem analisados
	cLastRun     := AllTrim( SuperGetMv( 'MV_X_PNC12',,"" ) )
	
	if _cPedSol == '3'		// Usuário escolhe
		_cPedSol := cValToChar( Aviso( 'Tipo de Documento',;
									'Devido a necessidade de estruturas de tela diferentes para a gravação de solicitações de compras e pedidos de compras, antes de iniciarmos, '+;
									'preciso que defina qual é o tipo de documento que gostaria de gerar na finalização do carrinho.',;
									{ 'Pedido de Compra', 'Solicitação' }, 3 ) )
	endif

	// Botões da EnchoiceBar
	// aAdd( aButtons, { "BTNWARN"  , {|| fShowEv() }           , "Riscos de Ruptura" } )
	// aAdd( aButtons, { "BTNNOTIFY", {|| fShowEv( aColPro[ oBrwPro:nAt][nPosPrd] ) }, "Eventos do Produto" } )
	aAdd( aButtons, { "BMPMANUT" , {|| pflManut() }, "Perfis de Cálculo" } )
	aAdd( aButtons, { "BTNEMPEN" , {|| iif( len( aColPro ) > 0, fShowEm( aColPro[ oBrwPro:nAt][nPosPrd] ), Nil ) }, "Empenhos do Produto" } )
	aAdd( aButtons, { "BTNROTULO", {|| rotProd() }, "Rótulos do Produto (F7)" } )
	aAdd( aButtons, { "BTNPEDIDO", {|| iif( len( aColPro ) > 0, fSolPend(), Nil ) }, "Solicitações de Compra" } )
	aAdd( aButtons, { "BTNPEDIDO", {|| iif( len( aColPro ) > 0, fPedFor(), Nil ) }, "Pedidos em Aberto" } )
	aAdd( aButtons, { "BTNPEDIDO", {|| iif( len( aColPro ) > 0, U_JSSHOWOP(), Nil ) }, "OPs em Aberto" } )
	aAdd( aButtons, { "BTNENTR"  , {|| iif( len( aColPro ) > 0, entryDocs( aColPro[ oBrwPro:nAt ][nPosPrd] ), Nil ),;
									   priceCheck( aColPro[ oBrwPro:nAt ][nPosPrd] ),;
									   oBrwPro:LineRefresh() }, "Entradas" } )
	aAdd( aButtons, { "BTNSAIDA" , {|| iif( len( aColPro ) > 0, outPuts( aColPro[ oBrwPro:nAt ][nPosPrd] ), Nil ) }, "Saídas" } )
	aAdd( aButtons, { "BTNPAICFG", {|| fManPar(), aConfig := U_JSGETCFG(.F. /* lAuto */) }, "Parâmetros Internos (F12)" } )
	aAdd( aButtons, { "BTNCONFIG", {|| oBrwPro:Config() }, "Configurar Janela de Produtos" } )
	aAdd( aButtons, { "BTNCONFIG", {|| oUsrPref := U_JSCOLSIZ( aHeaPro, oUsrPref ) }, "Tamanho das colunas" } )
	aAdd( aButtons, { "BTNFILIAL", {|| _aFil := userFil( _aFil ),;
									Processa( {|lEnd| fLoadInf(,,@lEnd) }, 'Aguarde!','Executando filtro de produtos...', .T. ),;
									saveData() }, "Selecionar Filiais" } )
	aAdd( aButtons, { "BTNFILTRO", {|| _aFilters := prodFilter( _aFilters ),;
									Processa( {|lEnd| fLoadInf(,,@lEnd) }, 'Aguarde!','Executando filtro de produtos...', .T. ) }, "Filtro" } )
	aAdd( aButtons, { "BTNPRINT" , {|| iif( len( aColPro ) > 0, printBrw( oBrwPro ), Nil ) }, 'Exportar dados de produtos' } )
	aAdd( aButtons, { "BTNPRDFOR", {|| impPrdFor() }, 'Importar Vínculo Produto x Fornecedor' } )
	aAdd( aButtons, { "BTNIMPORT", {|| cLastRun := AllTrim(impData( cLastRun )) }, "Importar Indices dos Produtos" } )
	aAdd( aButtons, { "BTNCONFIG", {|| U_JSCFPDCO() }, "Configurar Layout do Relatório de Pedido" } )
	aAdd( aButtons, { "BTNPROD"  , {|| iif( len( aColPro ) > 0, manutProd( aColPro[oBrwPro:nAt][nPosPrd] ), Nil ) }, 'Manutenção do Produto' } )
	aAdd( aButtons, { "BTNPRMRP" , {|| iif( len( aColPro ) > 0, mrpRemove( aColPro[oBrwPro:nAt][nPosPrd] ), Nil ) }, 'Remover do MRP' } )
	aAdd( aButtons, { "BMPCONSUL", {|| iif( len( aColPro ) > 0, viewKardex( aColPro[oBrwPro:nAt][nPosPrd] ), Nil ) }, 'Consultar Kardex do Produto'} )
	aAdd( aButtons, { "BMPCONSUL", {|| iif( len( aColPro ) > 0, U_JSSEQCAL( aColPro[oBrwPro:nAt][nPosPrd] ), Nil ) }, 'Sequência de Cálculo da Sugestão'} )

	// Valida existência do parâmetro para que o sistema possa alimentar a data e hora da última execução do recálculo dos dados de produtos
	cLastRun := AllTrim( SuperGetMv( 'MV_X_PNC12',,"" ) )
	cLastRev := U_JSLASTREV( cFilAnt )
	if ! GetMV( 'MV_X_PNC12', .T. /* lCheck */ )
		Hlp( 'MV_X_PNC12',;
			 'Parâmetro interno que armazena data da última execução do JOB de recálculo dos índices individuais dos produtos '+;
			 'não foi localiado no dicionário de dados!',;
			 'Faz-se necessária a execução do UPDDISTR com dicionário da rotina igual ou superior a 04.0001 de 16/10/2024' )

	elseif Empty( cLastRun ) .or. CtoD( SubStr( cLastRun, 1, 10 ) ) < (Date()-3) 
		Hlp( 'JOBLASTRUN',;
			 'A T E N Ç Ã O ! Foi constatado que o agendamento de recálculo dos índices individuais dos produtos '+;
			 iif( Empty( cLastRun ), 'nunca foi executado!', 'não é executado desde '+ cLastRun ) +'.',;
			 'Verifique juntamente com a equipe responsável pelo Protheus se o agendamento foi configurado corretamente pois a defasagem nos cálulos dos índices '+;
			 'pode gerar falhas no processo de análise de compras e, consequentemente, rupturas indesejadas de estoque.' )
	endif

	// Nova interface (MV_X_PNC24 = 2): mesma preparação acima, com a tela principal em HTML/JavaScript numa janela
	// própria em tela cheia; as regras e o motor de cálculo continuam nas funções deste fonte
	if lSSWeb
		ssWebMain( aCabFor )
		oAliFor:Delete()
		oPAs:Delete()
		if ValType( oRestore ) == 'J'
			FreeObj( oRestore )
			oRestore := Nil
		endif
		if Select( cZB3 ) > 0
			( cZB3 )->( DBCloseArea() )
		endif
		Return ( Nil )
	endif

	DEFINE MSDIALOG oDlgCom TITLE AllTrim( SM0->M0_FILIAL ) +" | SmartSupply - Painel de Compras - "+ U_JSGETVER() FROM 000, 000  TO aSize[06], aSize[05] COLORS 0, 16777215 PIXEL STYLE DS_MODALFRAME
	oDlgCom:lEscClose := .F.		// Desabilita fechamento da tela com tecla ESC

	// Group para separar a tela em duas partes na vertical
	@ 030, 000 GROUP oGroup1 TO nVer*NPERCSUP, nHor OF oDlgCom COLOR 0, 16777215 PIXEL
	@ nVer*NPERCSUP, 000 GROUP oGrpPro TO nVer, nHor OF oDlgCom COLOR 0, 16777215 PIXEL

	oLayer := FWLayer():New()
	oLayer:Init( oDlgCom )
	oLayer:AddLine( "line1", round((250/aSize[6])*100,0), .T. )
	
	nSizePCP := colSize( 05, 060, .T. /* lStatic */ )
	nSizeFor := colSize( 30, 000, .F. /* lStatic */ )
	nSizeFil := colSize( 25, 230, .T. /* lStatic */ )
	nSizeDsh := colSize( 100-nSizePCP-nSizeFor-nSizeFil, 000, .F. /* lStatic */ )
	
	oLayer:AddColumn( "colPcp" , nSizePCP, .F., "line1" )
	oLayer:AddColumn( "colFor" , nSizeFor, .F., "line1" )
	oLayer:AddColumn( "colPar" , nSizeFil, .F., "line1" )
	oLayer:AddColumn( "colDash", nSizeDsh, .F., "line1" )

	oLayer:AddWindow( 'colPcp' , 'winPcp', 'Produção', 100, .F., .F., /* {|| Nil } */, "line1")
	oLayer:AddWindow( 'colFor' , 'winFor' , 'Carrinhos x Fornecedor', 100, .F., .F., /* {|| Nil } */, "line1")
	oLayer:AddWindow( 'colPar' , 'winPar' , 'Filtros e Parâmetros', 100, .F., .F., /* {|| Nil } */, "line1")
	oLayer:AddWindow( 'colDash', 'winDash', 'Gráfico do Produto', 100, .F., .F., /* {|| Nil } */, "line1")
	
	oWinPcp  := oLayer:GetWinPanel( 'colPcp', 'winPcp', "line1")
	oWinFor  := oLayer:GetWinPanel( 'colFor' , 'winFor', "line1")
	oWinPar  := oLayer:GetWinPanel( 'colPar' , 'winPar', "line1")
	oWinDash := oLayer:GetWinPanel( 'colDash', 'winDash', "line1")
	
	oLayer:AddLine( "line2", 100-round(((250+60)/aSize[6])*100,0), .T. )
	oLayer:AddColumn( "colPro", 100, .F., "line2" )
	oLayer:AddWindow( 'colPro' , 'winPro' , 'Produtos | U.C.M.: '+ cLastRun +' | U.C.R.: '+ iif( Empty( cLastRev ), 'N/A', cLastRev ), 100, .F., .F., {|| Nil }, "line2")
	oWinPro  := oLayer:GetWinPanel( 'colPro' , 'winPro', "line2")
	oLine := oLayer:GetLinePanel( 'line2' )

	oImgPCP := TBitmap():New( 002, 002, 10, 10,"prod01.png",,.T.,oWinPcp,;
        {|| Nil },,.F.,.F.,,,.F.,,.T.,,.F.)
    oImgPCP:lAutoSize := .T.

	// Botão HTML para exibir itens a serem produzidos
	oBtnOPs := TButton():New( 062, 002, " ", oWinPcp,{|| iif( U_JSORDPRD(),;
														 Processa( {|lEnd| fLoadInf(,,@lEnd) }, 'Aguarde!','Executando filtro de produtos...', .T. ), Nil ),;
														 btnOpRefr() }, 040, 012,,,.F.,.T.,.F.,,.F.,,,.F. )
	oBtnOPs:CMSG := "Produtos a produzir..."
	oBtnOPs:CCAPTION := cValToChar( nPAs ) + " PA(s)"
	oBtnOPs:NWIDTH := (Len( AllTrim( oBtnOPs:CCAPTION ) )+1)*10
	oBtnOPs:SetCss( "QPushButton { border-style:outset; background-color:#e6e6f9; color:#6495ED; font:12px Calibri; border-radius:10px; text-align:center; border: 1px solid #e6e6f9; }" )

	oBrwFor := FWBrowse():New( oWinFor )
	oBrwFor:SetDataTable()
	oBrwFor:SetAlias( 'FORTMP' )
	oBrwFor:SetDoubleClick( {|oBrwFor| fCarCom( FORTMP->A2_COD, FORTMP->A2_LOJA ) } )
	aEval( aCabFor, {|x| oBrwFor:AddColumn( aClone( x ) ) } )
	oBrwFor:SetEditCell( .T. )
	oBrwFor:DisableReport()
	oBrwFor:DisableConfig()
	oBrwFor:SetFontBrowse( oTahoma )
	oBrwFor:SetLineHeight( 20 )
	oBrwFor:Activate()

	oBrwPro := FWBrowse():New( oWinPro )
	oBrwPro:SetDataArray()
	oBrwPro:SetArray( aColPro )
	oBrwPro:DisableReport()
	oBrwPro:AddLegend( "aColPro[oBrwPro:nAt]["+ cValToChar( nPosInc ) +"] >= "+ cValToChar( aConfig[10] ), LG_CRITICO, "Itens Criticos" )
	oBrwPro:AddLegend( "aColPro[oBrwPro:nAt]["+ cValToChar( nPosInc ) +"] < "+ cValToChar( aConfig[10] ) +" .and. "+;
					   "aColPro[oBrwPro:nAt]["+ cValToChar( nPosInc ) +"] >= "+ cValToChar( aConfig[11] ), LG_ALTO, "Alto Giro" )
	oBrwPro:AddLegend( "aColPro[oBrwPro:nAt]["+ cValToChar( nPosInc ) +"] < "+ cValToChar( aConfig[11] ) +" .and. "+;
					   "aColPro[oBrwPro:nAt]["+ cValToChar( nPosInc ) +"] >= "+ cValToChar( aConfig[12] ), LG_MEDIO, "Medio Giro" )
	oBrwPro:AddLegend( "aColPro[oBrwPro:nAt]["+ cValToChar( nPosInc ) +"] < "+ cValToChar( aConfig[12] ) +" .and. "+;
					   "aColPro[oBrwPro:nAt]["+ cValToChar( nPosInc ) +"] >= "+ cValToChar( aConfig[13] ), LG_BAIXO, "Baixo Giro" )  
	oBrwPro:AddLegend( "aColPro[oBrwPro:nAt]["+ cValToChar( nPosInc ) +"] < "+ cValToChar( aConfig[13] ), LG_SEMGIRO, "Sem Giro" )
	oBrwPro:AddMarkColumn( {|| iif( aColPro[oBrwPro:nAt][nPosChk], "LBOK", "LBNO" ) }, {|| fMarkPro() }, {|| Processa( {||fMarkAll() }, 'Aguarde...', 'Providenciando marcação...' ) } )
	// Colunas de rótulos do produto (JSROTULO) ao lado da legenda de criticidade e da marcação, na quantidade
	// definida em MV_X_PNC22 (0 = não exibe; máximo 10). São colunas de status, fora da configuração de colunas
	// salva pelo usuário, e o duplo clique abre a tela de rótulos do produto
	nRotCol := rotQtdCol()
	for nRot := 1 to nRotCol
		oBrwPro:AddStatusColumn( &("{|| rotCor( "+ cValToChar( nRot ) +" ) }"), {|| rotProd() } )
	next nRot
	oBrwPro:SetColumns( aHeaPro )
	// Largura das colunas de rótulo (logo após a legenda e a marcação) para a imagem do rótulo
	for nRot := 1 to nRotCol
		oBrwPro:GetColumn( 2 + nRot ):SetSize( ROT_LARG )
	next nRot
	// Índice da coluna na grid = posição do dado (legenda e marcação à frente) + colunas de rótulo inseridas antes
	oBrwPro:GetColumn(nPosFor + nRotCol):xF3 := "SA2"
	oBrwPro:SetEditCell( .T., {|| U_PCOMVLD() } )
	oBrwPro:SetPreEditCell( {|oBrw,oCol,cPre| U_PCOMPRE(oBrw, oCol, cPre) } )
	oBrwPro:SetChange( {|| Processa( {|| iif( ValType( oDash ) == 'O', fLoadAna(), Nil ) }, 'Aguarde!', 'Analisando sazonalidade do produto...' ) } )
	oBrwPro:Activate()
	
	@ 12, 10 SAY oLblPrj PROMPT "Projeção de estoque para..." SIZE 080, 011 OF oWinPar FONT oFntTxt COLORS 8421504, 16777215 PIXEL
	oDias := tSpinBox():new( 10, 90, oWinPar, {|x| nSpinBx := x, Processa( {|lEnd| fLoadInf(,,@lEnd) }, 'Aguarde!','Executando filtro de produtos...', .T. ) }, 28, 13)
    oDias:setRange( 1, 360 )
    oDias:setStep( 1 )
    oDias:setValue( nSpinBx )
	@ 12, 120 SAY oLblDia PROMPT "dias ( até "+ fRetDia( nSpinBx, .T. ) +" )" SIZE 080, 011 OF oWinPar FONT oFntTxt COLORS 8421504, 16777215 PIXEL
	
	oBmpCri := TBitmap():New(030, 010, 10, 10, LG_CRITICO /*cResName*/, /*cBmpFile*/, .T./*lNoBorder*/, oWinPar, /*bLClicked*/, /*bRClicked*/, /*lScroll*/, /*lStretch*/, /*oCursor*/, /*uParam14*/, /*uParam15*/, /*bWhen*/, .T./* lDimPixels */, /*bValid*/)
	oBmpAlt := TBitmap():New(040, 010, 10, 10, LG_ALTO    /*cResName*/, /*cBmpFile*/, .T./*lNoBorder*/, oWinPar, /*bLClicked*/, /*bRClicked*/, /*lScroll*/, /*lStretch*/, /*oCursor*/, /*uParam14*/, /*uParam15*/, /*bWhen*/, .T./* lDimPixels */, /*bValid*/)
	oBmpMed := TBitmap():New(050, 010, 10, 10, LG_MEDIO   /*cResName*/, /*cBmpFile*/, .T./*lNoBorder*/, oWinPar, /*bLClicked*/, /*bRClicked*/, /*lScroll*/, /*lStretch*/, /*oCursor*/, /*uParam14*/, /*uParam15*/, /*bWhen*/, .T./* lDimPixels */, /*bValid*/)
	oBmpBai := TBitmap():New(060, 010, 10, 10, LG_BAIXO   /*cResName*/, /*cBmpFile*/, .T./*lNoBorder*/, oWinPar, /*bLClicked*/, /*bRClicked*/, /*lScroll*/, /*lStretch*/, /*oCursor*/, /*uParam14*/, /*uParam15*/, /*bWhen*/, .T./* lDimPixels */, /*bValid*/)
	oBmpSem := TBitmap():New(070, 010, 10, 10, LG_SEMGIRO /*cResName*/, /*cBmpFile*/, .T./*lNoBorder*/, oWinPar, /*bLClicked*/, /*bRClicked*/, /*lScroll*/, /*lStretch*/, /*oCursor*/, /*uParam14*/, /*uParam15*/, /*bWhen*/, .T./* lDimPixels */, /*bValid*/)

	@ 30, 20 CHECKBOX oGir001 VAR lGir001 PROMPT "Críticos" ;
	SIZE 048, 008 OF oWinPar COLORS 8421504, 16777215 FONT oFntCbo ON CHANGE Processa( {|| chgFilter(2),;
	oBrwPro:SetArray( aColPro ),oBrwPro:UpdateBrowse()}, 'Aguarde!','Executando filtro de produtos...' ) PIXEL

	@ 40, 20 CHECKBOX oGir002 VAR lGir002 PROMPT "Alto Giro" ;
	SIZE 048, 008 OF oWinPar COLORS 8421504, 16777215 FONT oFntCbo ON CHANGE Processa( {|| chgFilter(2),;
	oBrwPro:SetArray( aColPro ),oBrwPro:UpdateBrowse() }, 'Aguarde!','Executando filtro de produtos...' ) PIXEL

	@ 50, 20 CHECKBOX oGir003 VAR lGir003 PROMPT "Médio Giro" ;
	SIZE 048, 008 OF oWinPar COLORS 8421504, 16777215 FONT oFntCbo ON CHANGE Processa( {|| chgFilter(2),;
	oBrwPro:SetArray( aColPro ),oBrwPro:UpdateBrowse() }, 'Aguarde!','Executando filtro de produtos...' ) PIXEL

	@ 60, 20 CHECKBOX oGir004 VAR lGir004 PROMPT "Baixo Giro" ;
	SIZE 048, 008 OF oWinPar COLORS 8421504, 16777215 FONT oFntCbo ON CHANGE Processa( {|| chgFilter(2),;
	oBrwPro:SetArray( aColPro ),oBrwPro:UpdateBrowse() }, 'Aguarde!','Executando filtro de produtos...' ) PIXEL

	@ 70, 20 CHECKBOX oGir005 VAR lGir005 PROMPT "Sem Giro" ;
	SIZE 048, 008 OF oWinPar COLORS 8421504, 16777215 FONT oFntCbo ON CHANGE Processa( {|| chgFilter(2),;
	oBrwPro:SetArray( aColPro ),oBrwPro:UpdateBrowse() }, 'Aguarde!','Executando filtro de produtos...' ) PIXEL
	
	oRadMenu := TRadMenu():New( 30, 70, aRadMenu,, oWinPar,,,,,,,,100,12,,,,.T.)
	oRadMenu:bSetGet := {|u| iif( pCount()==0, nRadMenu, nRadMenu := u ) }
	oRadMenu:bChange := {|| Processa( {|| chgFilter( 1 ),;
										  oBrwPro:SetArray( aColPro ),;
										  oBrwPro:UpdateBrowse() }, 'Aguarde!','Executando filtro de produtos...' ) }

	// Perfil de cálculo da análise: perfis ativos do cadastro de perfis (Outras Ações > Perfis de Cálculo)
	oCboPer := TComboBox():New( 75, 70, {|u| if( PCount() > 0, cPerfil := u, cPerfil ) }, U_JSPFLCBO( cPerfil ), 110, 14, oWinPar,,;
								{|| pflTroca() },,,,.T.,,,,,,,,,'cPerfil', 'Perfil Calc.', 1 )

	oBtnFil := TBitmap():New( 30, 180, 30, 30, "filter.png", Nil, .T., oWinPar,;
        {|| _aFilters := prodFilter( _aFilters ),;
		   iif( !_aFilters[len(_aFilters)], Processa( {|lEnd| fLoadInf(,,@lEnd) }, 'Aguarde!','Executando filtro de produtos...', .T. ) , Nil ) },; 
		nil, .F., .F., nil, nil, .F., nil, .T., nil, .F.)

	@ 06, 04 SAY oLblPer PROMPT "Período: " SIZE (oWinDash:nWidth/2)*0.1, 011 OF oWinDash FONT oFntTxt COLORS 8421504, 16777215 PIXEL
	@ 04, 06+(oWinDash:nWidth/2)*0.1 MSCOMBOBOX oCboAna VAR cCboAna ITEMS aCboAna SIZE (oWinDash:nWidth/2)*0.3, 013 OF oWinDash COLORS 8421504, 16777215 FONT oFntCbo ON CHANGE Processa( {|| fLoadAna() }, 'Aguarde!', 'Analisando sazonalidade do produto...' ) PIXEL
	@ 04, 08+((oWinDash:nWidth/2)*0.4) MSGET oGetQtd VAR nGetQtd SIZE (oWinDash:nWidth/2)*0.1, 010 OF oWinDash PICTURE "@E 99" COLORS 8421504, 16777215 FONT oFntCbo ON CHANGE Processa( {|| fLoadAna() }, 'Aguarde!','Analisando sazonalidade do produto...' ) PIXEL
	oGetQtd:bWhen := {|| cCboAna != '4' }		// Tipo "Misto" tem 5 barras fixas, não permite configurar quantidade de períodos
	@ 06, 10+((oWinDash:nWidth/2)*0.5) SAY oLblAna PROMPT "..." SIZE (oWinDash:nWidth/2)*0.2, 011 OF oWinDash FONT oFntTxt COLORS 8421504, 16777215 PIXEL
	@ 04, 06+(oWinDash:nWidth/2)*0.6 MSCOMBOBOX oCboFil VAR cCboFil ITEMS aCboFil SIZE (oWinDash:nWidth/2)*0.3, 013 OF oWinDash COLORS 8421504, 16777215 FONT oFntCbo ON CHANGE Processa( {|| fLoadAna() }, 'Aguarde!', 'Analisando sazonalidade do produto...' ) PIXEL

	oPanAna := TPanel():New( 20, 0,, oWinDash,, .T.,, CLR_BLACK, CLR_BLACK, (oWinDash:nWidth/2),/*nButtom*/ (oWinDash:nHeight/2)-20 )

    oDash := JSWebChart():New()
    oDash:SetChtDef( COLUMNCHART )
    oDash:SetOwner( oPanAna )
    oDash:SetLegend( CONTROL_ALIGN_NONE )
 	oDash:SetAlinLb(CONTROL_ALIGN_RIGHT)
 	oDash:EnableMenu(.F.)
    oDash:SetMask(" *@* ")
    oDash:SetPicture( '@E 9,999,999' )
    oDash:Activate()

	ACTIVATE MSDIALOG oDlgCom CENTERED ON INIT Eval({|| EnchoiceBar( oDlgCom, bOk, bCancel,,aButtons ),;
														_aFilters := prodFilter( _aFilters ),;
														Processa( {|lEnd| fLoadInf(,,@lEnd),;
																	  fCarCom( FORTMP->A2_COD, FORTMP->A2_LOJA, .T. /* lRecalc */ ) }, 'Aguarde!','Executando filtro de produtos...', .T. ) }) 
														
	oAliFor:Delete()
	oPAs:Delete()	// Apaga alias temporário de PAs
	if ValType( oRestore ) == 'J'	
		FreeObj( oRestore )
		oRestore := Nil
	endif

	// Encerra a área de PNC_PROD_ aberta por openZB3() no início da rotina
	if Select( cZB3 ) > 0
		( cZB3 )->( DBCloseArea() )
	endif

Return ( Nil )

/*/{Protheus.doc} openZB3
Garante que a tabela de índices por produto (PNC_PROD_<empresa>, fora do dicionário de dados)
esteja aberta e indexada sob o alias igual ao próprio nome físico (cZB3), do jeito que o restante
da rotina referencia (cZB3)->(...). Idempotente: não reabre se a área já estiver aberta, permitindo
chamadas repetidas a partir de qualquer ponto do fluxo (tela principal, cálculo em lote, telas de
eventos, importação de CSV etc.) sem risco de abrir a mesma tabela duas vezes nem de fechar uma
área que outra chamada ainda precise.
@type function
@version 12.1.2510
@author Jean Carlos Pandolfo Saggin
@since 05/08/2026
@return logical, lSuccess
/*/
static function openZB3()

	local lSuccess := .T. as logical

	if Select( cZB3 ) == 0
		if ! TCCanOpen( cZB3 )
			lSuccess := .F.
		else
			// lShared=.T.: todas as gravações em cZB3 usam RecLock/MsUnlock (lock de registro), então
			// exclusivo no arquivo inteiro era desnecessário e, mantido pela sessão inteira da tela,
			// bloqueava qualquer outra abertura da tabela (ex.: o assistente de configuração
			// U_JSGLBPAR ao tentar ler a estrutura atual para aplicar um ajuste de dicionário)
			DBUseArea( .T. /* lNewArea */, 'TOPCONN', cZB3, cZB3, .T. /* lShared */, .F. )
			( cZB3 )->( DBSetIndex( cZB3 +'_01' ) )
		endif
	endif

return lSuccess

/*/{Protheus.doc} JSENTRDC
Função para permitir a chamada da função a partir de fontes externos desenvolvidos pelo próprio cliente
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 1/13/2025
@param cDoc, character, ID do documento de entrada
@param cSerie, character, Serie do documento de entrada
@param cFornece, character, ID do fornecedor
@param cLoja, character, Loja do fornecedor
@param cTipo, character, Tipo do documento de entrada
/*/
User Function JSENTRDC( cDoc, cSerie, cFornece, cLoja, cTipo )
return entryDocs( Nil, cDoc, cSerie, cFornece, cLoja, cTipo )

/*/{Protheus.doc} entryDocs
Função para exibir os documentos de entrada relacionados ao produto
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 16/08/2024
@param cProduto, character, ID do produto
@param cDoc, character, ID do documento de entrada
@param cSerie, character, Serie do documento de entrada
@param cFornece, character, ID do fornecedor
@param cLoja, character, loja do fornecedor
@param cTipo, character, Tipo do documento de entrada
/*/
static function entryDocs( cProduto, cDoc, cSerie, cFornece, cLoja, cTipo )
	
	local aArea    := getArea()
	local cQuery   := "" as character
	local aButtons := {{"KARDEX", {|| viewKardex(iif(cProduto<>Nil,cProduto,SD1TMP->D1_COD)) }, 'Consultar Kardex do Produto' }} as array
	local lSuccess := .T. as logical
	local bOk      :={|| iif( lDocEntr, lSuccess := checkDoc( oBrowse, SD1TMP->D1_FILIAL, cDoc, cSerie, cFornece, cLoja, cTipo ), Nil), iif( lSuccess, oDlgDoc:End(), Nil )}
	local bCancel  :={|| oDlgDoc:End()}
	local aFields  := FWSX3Util():GetAllFields( 'SD1', .F. /* lVirtual */ )
	local bValid   :={|| .T. }
	local bInit    :={|| EnchoiceBar( oDlgDoc, bOk, bCancel,,aButtons )} 
	local oPanDoc        as object
	local oPanPed		 as object
	local oPanFld1       as object
	local oPanFld3		 as object
	local aColumns := {} as array
	local aFldCol  := {} as array
	local nX       := 0  as numeric
	local lEnable  := .T. as logical
	local cAlias   := "SD1TMP" as character
	local oTmp     as object
	local aLast    := {} as array
	
	// Última compra
	local oGetUPr  as object
	local oGetUQt  as object
	local oGetUDt  as object
	local oGetUPz  as object
	local oGetNF   as object
	local oGetUFo  as object
	local oGetUFi  as object
	local nIniHor  := 0 as numeric
	local nLine    := 0 as numeric
	local oBtnTab  as object
	local oBtnIgn  as object
	local oBtnLuc  as object
	local oBtnDOp  as object
	local oBtnICV  as object
	local oBtnCSL  as object
	local oBtnIRP  as object
	local oBtnIna  as object
	local oBtnFin  as object
	local oBtnIPS  as object
	local nEmpr    := 0 as numeric
	local cDB      := TCGetDB()
	local cFilHist := cFilAnt
	local cMasters := AllTrim( SuperGetMv( 'MV_X_PNC15',, '000000' ) )
	local lDocEntr := .F. as logical
	local aOptions := {} as array
	local aStruct  := {} as array
	local cType    := "" as character
	local cSerCFI  := PADR( AllTrim( SuperGetMv( 'MV_X_PNC17',,'' ) ),TAMSX3('D1_SERIE')[1], ' ' )		// Série para notas de complemento de valor financeiro
	local oSize    as object
	local oSize1   as object

	// Cabeçalho
	Private oGetCod  as object
	Private oGetDes  as object
	Private oGetUM   as object
	Private oGetNCM  as object
	Private oGetUOC  as object
	Private oGetTab  as object
	Private oGetUNF  as object

	// Entrada
	Private oPanFld2 as object
	Private oGetTES  as object
	Private oGetDTE  as object
	Private oGetICM  as object
	Private oValICM  as object
	Private oGetIPI  as object
	Private oValIPI  as object
	Private oGetFre  as object
	Private oValFre  as object
	Private oGetICF  as object
	Private oValICF  as object
	Private oGetOut  as object
	Private oValOut  as object
	Private oGetFin  as object
	Private oValFin  as object
	Private oGetPC   as object
	Private oValPC   as object
	Private oGetST   as object
	Private oValST   as object
	Private oGetMVA  as object
	Private oGetCuL  as object
	Private oGetCuM  as object
	Private oGrpCom  as object

	// Saída
	Private oGetLuc  as object		// Lucro pretendido
	Private oGetPCV  as object		// PIS/COFINS Venda
	Private oGetICV  as object		// ICMS Venda
	Private oGetOpe  as object		// Percentual custo operacional
	Private oGetCSL  as object		// Percentual CSLL
	Private oGetIRP  as object		// Percentual IRPJ
	Private oGetIna  as object		// Índice Inadimplência
	Private oGetTCV  as object		// Total custo variável
	Private oGetFiV  as object		// Custo financeiro (desconto conforme forma de pagamento)
	Private oGetIPS  as object		// IPI de saída
	Private oGetPSL  as object		// Preço sem lucro
	Private oGetSug  as object		// Sugestão preço de venda
	Private oGetPrc  as object		// Preço de venda
	Private oGetMg1  as object		// Margem do preço sugerido
	Private oGetScI  as object		// Preço sugerido + IPI
	Private oGetMg2  as object		// Margem sobre o preço vigente
	Private oGetPCI  as object		// Preço final com IPI

	// Dados do produto
	Private cGetCod := "" as character
	Private cGetDes := "" as character
	Private cGetUM  := "" as character
	Private nGetUOC := 0 as numeric
	Private cGetNCM := "" as character
	Private cGetTab := PADR(SuperGetMV( 'MV_TABPAD',,Space(TAMSX3('DA1_CODTAB')[1]) ), TAMSX3('DA0_CODTAB')[1], ' ')
	Private nGetUNF := 0 as numeric

	// Entrada
	Private cGetTES := Space( TAMSX3('D1_TES')[1] ) as character
	Private cGetDTE := Space( TAMSX3('F4_TEXTO')[1] ) as character
	Private nGetICM := 0 
	Private nValICM := 0
	Private cRICM   := " "
	Private nGetIPI := 0
	Private nValIPI := 0
	Private nGetFre := 0
	Private nValFre := 0  
	Private nGetICF := 0
	Private nValICF := 0
	Private nGetOut := 0
	Private nValOut := 0
	Private nGetFin := 0
	Private nValFin := 0
	Private nGetPC  := 0
	Private nValPC  := 0
	Private nGetST  := 0
	Private nValST  := 0
	Private nGetMVA := 0
	Private nGetCuL := 0
	Private nGetCuM := 0

	// Saída
	Private nGetLuc := 0
	Private nGetPCV := GetMV( 'MV_TXPIS'  ,,0 ) + GetMV( 'MV_TXCOFIN',,0 ) 										// PIS/COFINS Venda
	Private nGetICV := iif( GetMv( 'MV_X_PNC18', .T. ), GetMV( 'MV_X_PNC18' ), GetMV( 'MV_ICMPAD' ) ) 			// ICMS Venda (formação de preços)
	Private nGetOpe := GetMV( 'MV_X_PNC06',,0 )																	// Despesas Operacionais Venda
	Private nGetCSL := GetMV( 'MV_X_PNC07',,0 )																	// CSLL
	Private nGetIRP := GetMV( 'MV_X_PNC08',,0 )																	// IRPJ
	Private nGetIna := GetMV( 'MV_X_PNC09',,0 )																	// Índice Inadimplência
	Private nGetTCV := 0																						// Total Custo Variável
	Private nGetFiV := GetMV( 'MV_X_PNC10',,0 )																	// Custo Financeiro (custo cartão, desconto à vista...)
	Private nGetPSL := 0			// Preço sem lucro
	Private nGetSug := 0			// Sugestão Preço de Venda
	Private nGetMg1 := 0 			// Margem sobre o preço sugerido
	Private nGetScI := 0 as numeric	// Preço Sugerido + IPI
	Private nGetPrc := 0			// Preço de Venda Atual
	private nGetMg2 := 0			// Margem sobre o preço vigente
	private nGetPCI := 0 			// Preço final + IPI
	Private nGetIPS := 0 			// IPI de saída
	Private nOutFre := 0 as numeric	// Variável para armazenar valores complementares de frete
	
	// Ultima compra
	Private nGetUPr := 0			// Ultimo preço 
	Private nGetUQt := 0			// Quantidade da ultima compra
	Private dGetUDt := StoD('')		// Data ultima compra
	Private cGetUPz := Space( 100 )	// Descrição Ultimo Prazo de Compra 
	Private cGetNF  := Space( TAMSX3( 'F1_DOC' )[1] )		// Número da ultima nota de compra
	Private cGetUFo := Space( 100 )	// Ultimo fornecedor do material
	Private cGetUFi := Space( len( cFilAnt ) )				// Ultima filial que foi dado entrada em nota com o produto
	Private cUFFor  := ""
	Private oBrwDoc     as object
	Private oDlgDoc     as object
	Private cPrdAlt   := "" as character
	Private lValueChg := .F. as logical
	Private cFornSM0  := "" as character

	default cProduto := ""
	default cDoc     := ""
	default cSerie   := ""
	default cFornece := ""
	default cLoja    := ""
	default cTipo    := ""

	// Campos de tabelas diferentes da tabela principal
	aAdd( aFields, "A2_NOME" )
	aAdd( aFields, "A2_EST" )
	aAdd( aFields, "B1_DESC" )

	// Valida o tipo de documento que o usuário clicou para abrir a rotina de formação de preços
	if ! Empty( cTipo ) .and. ! cTipo == 'N'
		Hlp( 'TIPODOC',;
			 'O tipo do documento não permite abertura da tela de formação de preços',;
			 'Apenas notas do tipo NORMAL são consideradas pela rotina de formação de preços. Selecione outro documento e tente novamente' )
		return Nil
	endif
	lDocEntr := ! Empty( cDoc ) .and. ! Empty( cSerie ) .and. ! Empty( cFornece ) .and. ! Empty( cLoja )

	// Tratativa para que, quando chamada da função for a partir de outras rotinas, trata a filial _aFil para evitar error-log devido a variável não existente.
	if ! Type( '_aFil' ) == 'A'
		_aFil := { cFilAnt }
	endif
	
	// Quando  produto não for informado no filtro, exibe os produtos no browse
	if Empty( cProduto )
		aFldCol := { "D1_FILIAL", "D1_ITEM", "D1_COD","B1_DESC", "D1_EMISSAO", "D1_DTDIGIT", "D1_DOC", "D1_SERIE", "D1_FORNECE", "D1_LOJA", "A2_NOME", "A2_EST", "D1_QUANT",; 
						"D1_VUNIT", "D1_TOTAL", "D1_VALDESC", "F1_X_FPRC", "D1_TIPO" }
	else
		cGetCod := cProduto
		cGetDes := RetField( 'SB1', 1, FWxFilial( 'SB1' ) + cProduto, 'B1_DESC' )
		cGetUM  := RetField( 'SB1', 1, FWxFilial( 'SB1' ) + cProduto, 'B1_UM' )
		cGetNCM := RetField( 'SB1', 1, FWxFilial( 'SB1' ) + cProduto, 'B1_POSIPI' )
		nGetLuc := getLucro( cProduto, SuperGetMV( 'MV_X_PNC05',,0 ) )
		nGetIPS := RetField( 'SB1', 1, FWxFilial( 'SB1' ) + cProduto, 'B1_IPI' )
		aFldCol := { "D1_FILIAL", "D1_EMISSAO", "D1_DTDIGIT", "D1_DOC", "D1_SERIE", "D1_ITEM", "D1_FORNECE", "D1_LOJA", "A2_NOME", "A2_EST", "D1_QUANT",; 
						"D1_VUNIT", "D1_TOTAL", "D1_VALDESC", "F1_X_FPRC", "D1_TIPO"  }
	endif

	// Monta expressão IN para desconsiderar documentos de entrada de empresas do mesmo grupo
	// econômico no momento da consulta de histórico - reusa montaSM0() (mesma fonte usada em
	// betterSupplier/qryAvgLt/querySupplyers), que já respeita o TRFFIL da filial: desconsidera
	// apenas quando TRFFIL estiver desativado; devolve vazio (nenhuma exclusão) quando ativo
	cFornSM0 := montaSM0()

	if len( _aFil ) > 0
		cQuery := "SELECT TEMP.* FROM ( "+ CEOL
		for nEmpr := 1 to len( _aFil )

			aStruct := {}
			cFilAnt := _aFil[nEmpr]
			// Query para análise 
			cQuery += "SELECT " + CEOL
			// Adiciona todos os campos do vetor na query
			aEval( aFields, {|x| cQuery += x +', ',;
								 aAdd( aStruct, { x, GetSX3Cache( x, 'X3_TIPO' ), GetSX3Cache( x, 'X3_TAMANHO' ), GetSX3Cache( x, 'X3_DECIMAL' ) } ) } )
			cQuery += "D1.R_E_C_N_O_ RECSD1, " + CEOL
			aAdd( aStruct, { 'RECSD1', 'N', 9, 0 } )
			if SF1->( FieldPos( 'F1_X_FPRC' ) ) > 0
				cQuery += " CASE WHEN F1.F1_X_FPRC = 'S' THEN 'S' ELSE 'N' END AS F1_X_FPRC, " + CEOL
			else
				cQuery += " 'N' AS F1_X_FPRC, " + CEOL
			endif
			aAdd( aStruct, { 'F1_X_FPRC', 'C', 1, 0 } )
			
			cQuery += "COALESCE(" + CEOL

			// Soma valores de notas de complemento
			cQuery += "( SELECT SUM( COMP.D1_TOTAL ) FROM "+ RetSqlName( 'SD1' ) +" COMP " + CEOL
			cQuery += "  INNER JOIN "+ RetSqlName( 'SF1' ) +" F1 " + CEOL
			cQuery += "   ON F1.F1_FILIAL  = '"+ FWxFilial( 'SF1' ) +"' " + CEOL
			cQuery += "  AND F1.F1_DOC     = COMP.D1_DOC " + CEOL
			cQuery += "  AND F1.F1_SERIE   = COMP.D1_SERIE " + CEOL
			cQuery += "  AND F1.F1_FORNECE = COMP.D1_FORNECE " + CEOL
			cQuery += "  AND F1.F1_LOJA    = COMP.D1_LOJA " + CEOL
			cQuery += "  AND F1.F1_TPCOMPL = '1' " + CEOL		// Complemento de Preço
			cQuery += "  AND F1.D_E_L_E_T_ = ' ' " + CEOL
			cQuery += "  WHERE COMP.D1_FILIAL  = '"+ FWxFilial( 'SD1' ) +"' " + CEOL
			cQuery += "    AND COMP.D1_NFORI   = D1.D1_DOC " + CEOL
			cQuery += "    AND COMP.D1_SERIORI = D1.D1_SERIE " + CEOL
			cQuery += "    AND COMP.D1_ITEMORI = D1.D1_ITEM " + CEOL
			cQuery += "    AND COMP.D1_FORNECE = D1.D1_FORNECE " + CEOL
			cQuery += "    AND COMP.D1_LOJA    = D1.D1_LOJA " + CEOL
			cQuery += "    AND COMP.D1_TIPO    = 'C' " + CEOL
			cQuery += "    AND COMP.D_E_L_E_T_ = ' ' " + CEOL
			cQuery += " ),0) " +CEOL
			cQuery += " + " + CEOL
			cQuery += "COALESCE(" + CEOL
			cQuery += "(SELECT SUM(D1FRT.D1_TOTAL) D1_TOTAL "+ CEOL
			cQuery += "FROM "+ RetSqlName( 'SF8' ) +" F8 " + CEOL
			cQuery += "INNER JOIN "+ RetSqlName( 'SD1' ) +" D1FRT "+ CEOL
			cQuery += " ON D1FRT.D1_FILIAL  = '"+ FWxFilial( 'SD1' ) +"' " + CEOL
			cQuery += "AND D1FRT.D1_DOC     = F8.F8_NFDIFRE " +CEOL
			cQuery += "AND D1FRT.D1_SERIE   = F8.F8_SEDIFRE "+ CEOL
			cQuery += "AND D1FRT.D1_ITEM    = D1.D1_ITEM " + CEOL
			cQuery += "AND D1FRT.D1_COD     = D1.D1_COD "+ CEOL
			cQuery += "AND D1FRT.D1_FORNECE = F8.F8_TRANSP "+ CEOL
			cQuery += "AND D1FRT.D1_LOJA    = F8.F8_LOJTRAN "+ CEOL
			cQuery += "AND D1FRT.D_E_L_E_T_ = ' ' "+ CEOL
			cQuery += "WHERE F8.F8_FILIAL  = '"+ FWxFilial( 'SF8' ) +"' " +CEOL
			cQuery += "  AND F8.F8_NFORIG  = D1.D1_DOC " + CEOL
			cQuery += "  AND F8.F8_SERORIG = D1.D1_SERIE "+ CEOL
			cQuery += "  AND F8.F8_SEDIFRE = '"+ cSerCFI +"' " +CEOL
			cQuery += "  AND F8.D_E_L_E_T_ = ' ' ) " + CEOL
			cQuery += ",0) AS VALFIN, " + CEOL
			
			aAdd( aStruct, { 'VALFIN', 'N', 12, 2 } )

			cQuery += "COALESCE(" + CEOL
			cQuery += "(SELECT SUM(D1FRT.D1_TOTAL) D1_TOTAL "+ CEOL
			cQuery += "FROM "+ RetSqlName( 'SF8' ) +" F8 " + CEOL
			cQuery += "INNER JOIN "+ RetSqlName( 'SD1' ) +" D1FRT "+ CEOL
			cQuery += " ON D1FRT.D1_FILIAL  = '"+ FWxFilial( 'SD1' ) +"' " + CEOL
			cQuery += "AND D1FRT.D1_DOC     = F8.F8_NFDIFRE " +CEOL
			cQuery += "AND D1FRT.D1_SERIE   = F8.F8_SEDIFRE "+ CEOL
			cQuery += "AND D1FRT.D1_ITEM    = D1.D1_ITEM " + CEOL
			cQuery += "AND D1FRT.D1_COD     = D1.D1_COD "+ CEOL
			cQuery += "AND D1FRT.D1_FORNECE = F8.F8_TRANSP "+ CEOL
			cQuery += "AND D1FRT.D1_LOJA    = F8.F8_LOJTRAN "+ CEOL
			cQuery += "AND D1FRT.D_E_L_E_T_ = ' ' "+ CEOL
			cQuery += "WHERE F8.F8_FILIAL  = '"+ FWxFilial( 'SF8' ) +"' " +CEOL
			cQuery += "  AND F8.F8_NFORIG  = D1.D1_DOC " + CEOL
			cQuery += "  AND F8.F8_SERORIG = D1.D1_SERIE "+ CEOL
			cQuery += "  AND F8.F8_SEDIFRE <> '"+ cSerCFI +"' " +CEOL
			cQuery += "  AND F8.D_E_L_E_T_ = ' ') " + CEOL
			cQuery += ",0) AS VALFRT "+ CEOL
			
			aAdd( aStruct, { 'VALFRT', 'N', 12, 2 } )

			cQuery += "FROM "+ RetSqlName( 'SD1' ) +" D1 " + CEOL
			
			// Faz Join com tabela de fornecedor
			cQuery += "LEFT JOIN "+ RetSqlName( 'SA2' ) +" A2 " + CEOL
			cQuery += " ON A2.A2_FILIAL  = '"+ FWxFIlial( 'SA2' ) +"' "+ CEOL
			cQuery += "AND A2.A2_COD     = D1.D1_FORNECE " + CEOL
			cQuery += "AND A2.A2_LOJA    = D1.D1_LOJA " + CEOL
			cQuery += "AND A2.D_E_L_E_T_ = ' ' " + CEOL

			cQuery += "INNER JOIN "+ RetSqlName( 'SF1' ) +" F1 " +CEOL
			cQuery += " ON F1.F1_FILIAL  = '"+ FWxFilial( 'SF1' ) +"' " + CEOL
			cQuery += "AND F1.F1_DOC     = D1.D1_DOC " + CEOL
			cQuery += "AND F1.F1_SERIE   = D1.D1_SERIE "+ CEOL
			cQuery += "AND F1.F1_FORNECE = D1.D1_FORNECE "+ CEOL
			cQuery += "AND F1.F1_LOJA    = D1.D1_LOJA "+ CEOL
			cQuery += "AND F1.F1_TIPO    = D1.D1_TIPO " + CEOL
			cQuery += "AND F1.D_E_L_E_T_ = ' ' " + CEOL

			cQuery += "INNER JOIN "+ RetSqlName( 'SB1' ) +" B1 " + CEOL
			cQuery += " ON B1.B1_FILIAL  = '"+ FWxFilial( 'SB1' ) +"' " + CEOL
			cQuery += "AND B1.B1_COD     = D1.D1_COD " + CEOL
			cQuery += "AND B1.D_E_L_E_T_ = ' ' " + CEOL

			cQuery += "WHERE D1.D1_FILIAL  = '"+ FWxFilial( 'SD1' ) +"' "+ CEOL
			if ! Empty( cProduto )
				cQuery += "  AND D1.D1_COD     = '"+ cProduto +"' " + CEOL
			endif
			if ! Empty( cDoc )
				cQuery += "  AND D1.D1_DOC     = '"+ cDoc +"'  " + CEOL
			endif
			if ! Empty( cSerie )
				cQuery += "  AND D1.D1_SERIE   = '"+ cSerie +"' " + CEOL
			endif
			if ! Empty(  cFornece )
				cQuery += "  AND D1.D1_FORNECE = '"+ cFornece +"' " + CEOL
			endif
			if ! Empty( cLoja )
				cQuery += "  AND D1.D1_LOJA    = '"+ cLoja +"' " + CEOL
			endif
			if ! Empty( cTipo )
				cQuery += "  AND D1.D1_TIPO    = '"+ cTipo +"' " + CEOL		// Apenas notas do tipo Normal
			else
				cQuery += "  AND D1.D1_TIPO    = 'N' " + CEOL
			endif

			// Desconsidera empresas do grupo (lista vazia quando a filial considera transferências entre elas)
			if ! Empty( cFornSM0 )
				cQuery += "  AND D1.D1_FORNECE NOT IN ( "+ cFornSM0 +" ) " + CEOL
			endif
			cQuery += "  AND D1.D1_TES     <> '"+ Space( TAMSX3('D1_TES')[1] ) +"' " + CEOL	// Apenas notas já classificadas
			cQuery += "  AND D1.D_E_L_E_T_ = ' ' " + CEOL
			
			if nEmpr < len( _aFil )
				cQuery += " UNION ALL " + CEOL
			endif
		next nEmpr
		
		// Muda o formato de encerramento da query conforme banco utilizado
		if AllTrim(cDB) $ "ORACLE|SQLSERVER" 
			cQuery += ") TEMP " + CEOL
		else
			cQuery += ") AS TEMP " + CEOL
		endif

		// Se o produto vier vazio, é porque está visualizando o documento de entrada inteiro
		if Empty( cProduto )
			cQuery += "ORDER BY TEMP.D1_ITEM, TEMP.D1_COD, TEMP.B1_DESC " + CEOL
		else
			cQuery += "ORDER BY TEMP.D1_EMISSAO DESC, TEMP.RECSD1 DESC " + CEOL
		endif
	endif
	cFilAnt := cFilHist		
	
	// Define as colunas do browse
	for nX := 1 to len( aFldCol )
		cType := GetSX3Cache( aFldCol[nX], 'X3_TIPO' )
		aAdd( aColumns, FWBrwColumn():New() )
		aColumns[len(aColumns)]:SetTitle( GetSX3Cache( aFldCol[nX], 'X3_TITULO' ) )
		aColumns[len(aColumns)]:SetType( cType )
		aColumns[len(aColumns)]:SetSize( GetSX3Cache( aFldCol[nX], 'X3_TAMANHO' )* 0.5 ) 
		aColumns[len(aColumns)]:SetDecimal( GetSX3Cache( aFldCol[nX], 'X3_DECIMAL' ) )
		aColumns[len(aColumns)]:SetData(&( getStrData( aFldCol[nX] ) ))
		aColumns[len(aColumns)]:SetAlign( getAlign( GetSX3Cache( aFldCol[nX], 'X3_TIPO' ) ) )
		aColumns[len(aColumns)]:SetPicture( GetSX3Cache( aFldCol[nX], 'X3_PICTURE' ) )
		// Quando existir combo configurado no dicionário de dados, atribui opções do combo às configurações
		if !Empty( GetSX3Cache( aFldCol[nX], 'X3_CBOX' ) )
			aOptions := StrTokArr(AllTrim(GetSX3Cache( aFldCol[nX], 'X3_CBOX' )),';')
			aColumns[len(aColumns)]:SetOptions( aOptions )
		endif
		aColumns[len(aColumns)]:SetReadVar( "SD1TMP->"+aFldCol[nX] )
		aColumns[len(aColumns)]:SetID( aFldCol[nX] )

	next nX

	aAdd( aColumns, FWBrwColumn():New() )
	aColumns[len(aColumns)]:SetTitle( 'Compl.Fin.' )
	aColumns[len(aColumns)]:SetType( 'N' )
	aColumns[len(aColumns)]:SetSize( 13 *0.5 )
	aColumns[len(aColumns)]:SetDecimal( 2 )
	aColumns[len(aColumns)]:SetData( {|| SD1TMP->VALFIN } )
	aColumns[len(aColumns)]:SetAlign( getAlign( 'N' ) )
	aColumns[len(aColumns)]:SetPicture( "@E 9,999,999.99" )
	aColumns[len(aColumns)]:SetReadVar( "SD1TMP->VALFIN" )
	aColumns[len(aColumns)]:SetID( "VALFIN" )

	aAdd( aColumns, FWBrwColumn():New() )
	aColumns[len(aColumns)]:SetTitle( 'Vlr. Frete' )
	aColumns[len(aColumns)]:SetType( 'N' )
	aColumns[len(aColumns)]:SetSize( 13 * 0.5 ) 
	aColumns[len(aColumns)]:SetDecimal( 2 )
	aColumns[len(aColumns)]:SetData( {|| SD1TMP->VALFRT } )
	aColumns[len(aColumns)]:SetAlign( getAlign( 'N' ) )
	aColumns[len(aColumns)]:SetPicture( "@E 9,999,999.99" )
	aColumns[len(aColumns)]:SetReadVar( "SD1TMP->VALFRT" )
	aColumns[len(aColumns)]:SetID( "VALFRT" )

	oTmp := FWTemporaryTable():New( cAlias )
	oTmp:SetFields( aStruct )
	oTmp:Create()

	// ConOut(cQuery)
	SQLToTrb( cQuery, aStruct, cAlias )
	DBSelectArea( cAlias )

	// Cálculo de dimensões e objetos
	oSize := FWDefSize():New( .T. /* lEnchoiceBar */, .T., 1000 )
	oSize:AddObject( 'DOC', 100, 30, .T., .T. )
	oSize:AddObject( 'CAB', 100, 40, .T., .F. )
	oSize:AddObject( 'CALC', 100, 200, .T., .F. )
	oSize:lProp := .T.
	oSize:Process()

	// Tamanho dos campos de cálculo
	oSize1 := FWDefSize():New( .F. /* lEnchoiceBar */, .T. /* lFixo */, oSize:GetDimension( 'CALC', 'YSIZE' ) )
	oSize1:lLateral := .T.
	oSize1:AddObject( 'CALC1', 20, 100, .T., .T. )
	oSize1:AddObject( 'CALC2', 50, 100, .T., .T. )
	oSize1:AddObject( 'CALC3', 30, 100, .T., .T. )
	oSize1:lProp := .T.
	oSize1:Process()

	// PE para substituir produto que vai receber o preço calculado pela rotina de formação de preços
	// Utilizado para os casos em que o preço de venda é calculado sobre o custo da matéria-prima, mas o produto que é vendido é o PA
	if ExistBlock( 'PEPNC06' )
		cPrdAlt := ExecBlock( 'PEPNC06', .F., .F., SD1TMP->D1_COD )
		if ! ValType( cPrdAlt ) == 'C' .or. Empty( cPrdAlt ) .or. !ExistCpo( "SB1", cPrdAlt, 1)
			cPrdAlt := SD1TMP->D1_COD
		endif
	else
		cPrdAlt := SD1TMP->D1_COD
	endif

	aLast := getLastDoc( SD1TMP->D1_COD )
	if Len( aLast ) > 0
		nGetUPr := aLast[1]
		nGetUQt := aLast[2]
		dGetUDt := aLast[3]
		cGetUPz := aLast[4]
		cGetNF  := aLast[5]
		cGetUFi := aLast[6]
		cGetUFo := aLast[7]
	endif

	// Documentos de entrada ligados ao produto atual
	oDlgDoc := TDialog():New( oSize:aWindSize[1], oSize:aWindSize[2], oSize:aWindSize[3], oSize:aWindSize[4],'Documentos de Entrada para o Produto',,,,,CLR_BLACK,CLR_WHITE,,,.T.)

	oPanDoc := TGroup():New( oSize:GetDimension( 'DOC', "LININI" ),;
								oSize:GetDimension( 'DOC', "COLINI" ),;
								oSize:GetDimension( 'DOC', "LINEND" ),;
								oSize:GetDimension( 'DOC', "COLEND" ), /* cTitle */,oDlgDoc,,,.T.)

	oPanPed := TGroup():New( oSize:GetDimension( 'CAB', "LININI" ),;
								oSize:GetDimension( 'CAB', "COLINI" ),;
								oSize:GetDimension( 'CAB', "LINEND" ),;
								oSize:GetDimension( 'CAB', "COLEND" ), '  Produto  '/* cTitle */,oDlgDoc,,,.T.)

	oPanFld1 := TGroup():New( oSize:GetDimension( 'CALC', "LININI" ),;
								oSize1:GetDimension( 'CALC1', "COLINI" ),;
								oSize:GetDimension( 'CALC', "LINEND" ),;
								oSize1:GetDimension( 'CALC1', "COLEND" ), '  Entrada  '/* cTitle */,oDlgDoc,,,.T.)

	oPanFld2 := TGroup():New( oSize:GetDimension( 'CALC', "LININI" ),;
								oSize1:GetDimension( 'CALC2', "COLINI" ),;
								oSize:GetDimension( 'CALC', "LINEND" ),;
								oSize1:GetDimension( 'CALC2', "COLEND" ), '  Formação de Preço '+; 
								AllTrim( RetField( 'SB1', 1, FWxFilial( 'SB1' ) + cPrdAlt, 'B1_DESC' ) ) +'  ' /* cTitle */,oDlgDoc,,,.T.)

	oPanFld3 := TGroup():New( oSize:GetDimension( 'CALC', "LININI" ),;
								oSize1:GetDimension( 'CALC3', "COLINI" ),;
								oSize:GetDimension( 'CALC', "LINEND" ),;
								oSize1:GetDimension( 'CALC3', "COLEND" ), '  Última Entrada  '/* cTitle */,oDlgDoc,,,.T.)

	oBrowse := FWBrowse():New( oPanDoc )
	oBrowse:SetDataTable()
	oBrowse:SetAlias( cAlias )
	oBrowse:DisableReport()
	oBrowse:DisableConfig()
	oBrowse:SetLineHeight( 20 )
	oBrowse:AddLegend( "SD1TMP->F1_X_FPRC == 'S'", 'BR_VERDE', 'Item revisado' )
	oBrowse:AddLegend( "! SD1TMP->F1_X_FPRC == 'S'", 'BR_VERMELHO', 'Item não revisado' )
	oBrowse:SetColumns( aColumns )
	oBrowse:bChange := {|| someChange( .T. /* lReset */), oDlgDoc:Refresh(), iif( ValType(oGetUOC) == 'O', oGetUOC:SetFocus(), Nil ), oBrowse:SetFocus() }
	oBrowse:SetEditCell( .T., {|| .T. } )
	oBrowse:GetColumn( aScan( aFldCol, {|x| AllTrim(x) == 'F1_X_FPRC' } ) +1 ):SetEdit(.T.)
	oBrowse:GetColumn( aScan( aFldCol, {|x| AllTrim(x) == 'F1_X_FPRC' } ) +1 ):SetReadVar( "SD1TMP->F1_X_FPRC" )
	oBrowse:Activate()

	// Group dados do produto
	nLine   := oSize:GetDimension( 'CAB', "LININI" ) + 10
	oGetCod   := doGet( nLine, 004, {|u| if( pCount()>0,cGetCod:=u,cGetCod ) }, oPanPed, 60, 10, "@x", 'cGetCod', 'Cod.Prod.', !lEnable, LBL_TOP )
	oGetCod:cF3 := GetSX3Cache( 'D1_COD', 'X3_F3' )
	oGetDes   := doGet( nLine, 074, {|u| if( pCount()>0,cGetDes:=u,cGetDes ) }, oPanPed, 140, 10, "@x", 'cGetDes', 'Descrição', !lEnable, LBL_TOP )
	oGetUM    := doGet( nLine, 224, {|u| if( pCount()>0,cGetUM:=u,cGetUM   ) }, oPanPed, 30, 10, "@x", 'cGetUM', 'Un.Med.', !lEnable, LBL_TOP )
	oGetNCM   := doGet( nLine, 264, {|u| if( pCount()>0,cGetNCM:=u,cGetNCM ) }, oPanPed, 60, 10, PesqPict('SB1','B1_POSIPI'), 'cGetNCM', 'NCM', !lEnable, LBL_TOP )
	oGetNCM:cF3 := GetSX3Cache( 'B1_POSIPI', 'X3_F3' )	
	oGetUOC   := doGet( nLine, 334, {|u| if( pCount()>0,nGetUOC:=u,nGetUOC ) }, oPanPed, 70, 10, "@E 9,999,999.99", 'nGetUOC', 'Prc.Compra', lEnable, LBL_TOP )
	oGetTab   := doGet( nLine, 414, {|u| if( pCount()>0,cGetTab:=u,cGetTab ) }, oPanPed, 40, 10, "@!", 'cGetTab', 'Tab.Preço', , LBL_TOP )
	oGetTab:cF3 := GetSX3Cache( 'C5_TABELA', 'X3_F3' )
	oGetUNF   := doGet( nLine, 464, {|u| if( pCount()>0,nGetUNF:=u,nGetUNF ) }, oPanPed, 70, 10, "@E 9,999,999.99", 'nGetUNF', 'Valor', !lEnable, LBL_TOP )

	// Entrada
	nLine := oSize:GetDimension( 'CALC', "LININI" ) + 10
	oGetTES   := doGet( nLine, 004, {|u| if( PCount()>0,cGetTES:=u,cGetTES ) }, oPanFld1, 40, 10, "@!", 'cGetTES', 'TES', lEnable )
	oGetTES:cF3 := "SF4"	// Pesquisa padrão cadastro de TES
	oGetDTE   := doGet( nLine, 095, {|u| if( PCount()>0,cGetDTE:=u,cGetDTE ) }, oPanFld1, 70, 10, "@x", 'cGetDTE',, !lEnable )
	nLine += 14
	oGetICM   := doGet( nLine, 004, {|u| if( PCount()>0,nGetICM:=u,nGetICM ) }, oPanFld1, 40, 10, "@R 9,999.99 %", 'nGetICM', 'ICMS', lEnable )
	// oGetICM:bChange := {|| nValICM := (nGetICM/100)*nGetUOC, someChange() }
	oValICM   := doGet( nLine, 095, {|u| if( PCOunt()>0,nValICM:=u,nValICM ) }, oPanFld1, 40, 10, "@E 9,999,999.99", 'nValICM',, !lEnable,,CLR_RED )
	oRICM     := doGet( nLine, 134, {|u| if( PCount()>0,cRICM:=u,cRICM ) }, oPanFld1, 10, 10, "@x", 'cRICM',, !lEnable )
	nLine += 14
	oGetIPI   := doGet( nLine, 004, {|u| if( pCOunt()>0,nGetIPI:=u,nGetIPI ) }, oPanFld1, 40, 10, "@R 9,999.99 %", 'nGetIPI', 'IPI', lEnable )
	// oGetIPI:bChange := {|| nValIPI := (nGetIPI/100)*nGetUOC, someChange() }
	oValIPI   := doGet( nLine, 095, {|u| if( PCount()>0,nValIPI:=u,nValIPI ) }, oPanFld1, 40, 10, "@E 9,999,999.99", 'nValIPI',, !lEnable )
	nLine += 14
	oGetFre   := doGet( nLine, 004, {|u| if( pCOunt()>0,nGetFre:=u,nGetFre ) }, oPanFld1, 40, 10, "@R 9,999.99 %", 'nGetFre', 'Frete', lEnable )
	// oGetFre:bChange := {|| nValFre := (nGetFre/100)*nGetUOC, someChange() }
	oValFre   := doGet( nLine, 095, {|u| if( PCount()>0,nValFre:=u,nValFre ) }, oPanFld1, 40, 10, "@E 9,999,999.99", 'nValFre',,!lEnable )
	nLine += 14
	oGetICF   := doGet( nLine, 004, {|u| if( pCOunt()>0,nGetICF:=u,nGetICF ) }, oPanFld1, 40, 10, "@R 9,999.99 %", 'nGetICF', 'ICMS Frete', lEnable )
	// oGetICF:bChange := {|| nValICF := (nGetICF/100)*nValFre, someChange() }
	oValICF   := doGet( nLine, 095, {|u| if( PCount()>0,nValICF:=u,nValICF ) }, oPanFld1, 40, 10, "@E 9,999,999.99", 'nValICF',,!lEnable,,CLR_RED )
	nLine += 14
	oGetOut   := doGet( nLine, 004, {|u| if( pCOunt()>0,nGetOut:=u,nGetOut ) }, oPanFld1, 40, 10, "@R 9,999.99 %", 'nGetOut', 'Outras Desp.',lEnable )
	// oGetOut:bChange := {|| nValOut := (nGetOut/100)*nGetUOC, someChange() }
	oValOut   := doGet( nLine, 095, {|u| if( PCount()>0,nValOut:=u,nValOut ) }, oPanFld1, 40, 10, "@E 9,999,999.99", 'nValOut',,!lEnable )
	nLine += 14
	oGetFin   := doGet( nLine, 004, {|u| if( pCOunt()>0,nGetFin:=u,nGetFin ) }, oPanFld1, 40, 10, "@R 9,999.99 %", 'nGetFin', 'Financeiro', lEnable )
	// oGetFin:bChange := {|| nValFin := (nGetFin/100)*nGetUOC, someChange() }
	oValFin   := doGet( nLine, 095, {|u| if( PCount()>0,nValFin:=u,nValFin ) }, oPanFld1, 40, 10, "@E 9,999,999.99", 'nValFin',,lEnable )
	// oValFin:bChange := {|| nGetFin := (nValFin/nGetUOC)*100, someChange() }
	nLine += 14
	oGetPC    := doGet( nLine, 004, {|u| if( pCOunt()>0,nGetPC :=u,nGetPC  ) }, oPanFld1, 40, 10, "@R 9,999.99 %", 'nGetPC', 'PIS/COFINS', !lEnable )
	// oGetPC:bChange := {|| nValPC := (nGetPC/100)*nGetUOC, someChange() }
	oValPC    := doGet( nLine, 095, {|u| if( PCount()>0,nValPC :=u,nValPC  ) }, oPanFld1, 40, 10, "@E 9,999,999.99", 'nValPC',, !lEnable,,CLR_RED )
	nLine += 14
	oGetST    := doGet( nLine, 004, {|u| if( pCOunt()>0,nGetST :=u,nGetST  ) }, oPanFld1, 40, 10, "@R 9,999.99 %", 'nGetST', 'ST', lEnable )
	// oGetST:bChange := {|| nValST := (nGetST/100)*nGetUOC, someChange() }
	oValST    := doGet( nLine, 095, {|u| if( PCount()>0,nValST :=u,nValST  ) }, oPanFld1, 40, 10, "@E 9,999,999.99", 'nValST',, !lEnable )
	nLine += 14
	oGetMVA   := doGet( nLine, 004, {|u| if( pCOunt()>0,nGetMVA:=u,nGetMVA ) }, oPanFld1, 40, 10, "@R 9,999.99 %", 'nGetMVA', 'MVA', !lEnable )
	nLine += 14
	oGetCuL   := doGet( nLine, 004, {|u| if( pCOunt()>0,nGetCuL:=u,nGetCuL ) }, oPanFld1, 40, 10, "@E 9,999,999.9999", 'nGetCuL', 'Custo Líq.', !lEnable )
	nLine += 14
	oGetCuM   := doGet( nLine, 004, {|u| if( pCOunt()>0,nGetCuM:=u,nGetCuM ) }, oPanFld1, 40, 10, "@E 9,999,999.9999", 'nGetCuM', 'Custo Médio', !lEnable )
	
	// Saída
	nIniHor := oSize1:GetDimension( 'CALC2', "COLINI" ) + 4
	nLine   := oSize:GetDimension( 'CALC', "LININI" ) + 10
	oGetLuc   := doGet( nLine, nIniHor+4, {|u| if( PCount()>0,nGetLuc:=u,nGetLuc ) }, oPanFld2, 40, 10, "@R 9,999.99 %", 'nGetLuc', 'Lucro' )
	oBtnLuc   := TButton():New( nLine, nIniHor+110, "Tornar Padrão",oPanFld2,{|| setLucro( SD1TMP->D1_COD, nGetLuc ), readGlobal(), someChange() }, 40,10,,,.F.,.T.,.F.,,.F.,,,.F. )
	oBtnLuc:bWhen := {|| GetMv( 'MV_X_PNC05', .T. /* lCheck */ ) .and. nGetLuc != getLucro( SD1TMP->D1_COD, GetMV( 'MV_X_PNC05') ) }

	nLine += 14
	oGetPCV   := doGet( nLine, nIniHor+4, {|u| if( PCount()>0,nGetPCV:=u,nGetPCV ) }, oPanFld2, 40, 10, "@R 9,999.99 %", 'nGetPCV', 'PIS/COFINS' )
	nLine += 14
	oGetICV   := doGet( nLine, nIniHor+4, {|u| if( PCount()>0,nGetICV:=u,nGetICV ) }, oPanFld2, 40, 10, "@R 9,999.99 %", 'nGetICV', 'ICMS' )
	oBtnICV   := TButton():New( nLine, nIniHor+110, 'Tornar Padrão', oPanFld2, { || PutMv( 'MV_X_PNC18', nGetICV ), readGlobal(), someChange() }, 40, 10,,,.F.,.T.,.F.,,.F.,,,.F. )
	oBtnICV:bWhen := {|| GetMv( 'MV_X_PNC18', .T. /* lCheck */ ) .and. nGetICV != GetMV( 'MV_X_PNC18') }

	nLine += 14
	oGetOpe   := doGet( nLine, nIniHor+4, {|u| if( PCount()>0,nGetOpe:=u,nGetOpe ) }, oPanFld2, 40, 10, "@R 9,999.99 %", 'nGetOpe', 'Desp.Oper' )
	oBtnDOp   := TButton():New( nLine, nIniHor+110, "Tornar Padrão",oPanFld2,{|| PutMV( 'MV_X_PNC06', nGetOpe ), readGlobal(), someChange() }, 40,10,,,.F.,.T.,.F.,,.F.,,,.F. )
	oBtnDOp:bWhen := {|| GetMv( 'MV_X_PNC06', .T. /* lCheck */ ) .and. nGetOpe != GetMV( 'MV_X_PNC06') }

	nLine += 14
	oGetCSL   := doGet( nLine, nIniHor+4, {|u| if( PCount()>0,nGetCSL:=u,nGetCSL ) }, oPanFld2, 40, 10, "@R 9,999.99 %", 'nGetCSL', 'CSLL' )
	oBtnCSL  := TButton():New( nLine, nIniHor+110, "Tornar Padrão",oPanFld2,{|| PutMV( 'MV_X_PNC07', nGetCSL ), readGlobal(), someChange() }, 40,10,,,.F.,.T.,.F.,,.F.,,,.F. )
	oBtnCSL:bWhen := {|| GetMv( 'MV_X_PNC07', .T. /* lCheck */ ) .and. nGetCSL != GetMV( 'MV_X_PNC07') }

	nLine += 14
	oGetIRP   := doGet( nLine, nIniHor+4, {|u| if( PCount()>0,nGetIRP:=u,nGetIRP ) }, oPanFld2, 40, 10, "@R 9,999.99 %", 'nGetIRP', 'IRPJ' )
	oBtnIRP   := TButton():New( nLine, nIniHor+110, "Tornar Padrão",oPanFld2,{|| PutMV( 'MV_X_PNC08', nGetIRP ), readGlobal(), someChange() }, 40,10,,,.F.,.T.,.F.,,.F.,,,.F. )
	oBtnIRP:bWhen := {|| GetMv( 'MV_X_PNC08', .T. /* lCheck */ ) .and. nGetIRP != GetMV( 'MV_X_PNC08') }

	nLine += 14
	oGetIna   := doGet( nLine, nIniHor+4, {|u| if( PCount()>0,nGetIna:=u,nGetIna ) }, oPanFld2, 40, 10, "@R 9,999.99 %", 'nGetIna', 'Inadimpl' )
	oBtnIna   := TButton():New( nLine, nIniHor+110, "Tornar Padrão",oPanFld2,{|| PutMV( 'MV_X_PNC09', nGetIna ), readGlobal(), someChange() }, 40,10,,,.F.,.T.,.F.,,.F.,,,.F. )
	oBtnIna:bWhen := {|| GetMv( 'MV_X_PNC09', .T. /* lCheck */ ) .and. nGetIna != GetMV( 'MV_X_PNC09') }

	nLine += 14
	oGetTCV   := doGet( nLine, nIniHor+4, {|u| if( PCount()>0,nGetTCV:=u,nGetTCV ) }, oPanFld2, 40, 10, "@R 9,999.99 %", 'nGetTCV', 'Tt.Cus.Var', !lEnable )
	nLine += 14
	oGetFiV   := doGet( nLine, nIniHor+4, {|u| if( PCount()>0,nGetFiV:=u,nGetFiV ) }, oPanFld2, 40, 10, "@R 9,999.99 %", 'nGetFiV', 'Financeiro' )
	oBtnFin   := TButton():New( nLine, nIniHor+110, "Tornar Padrão",oPanFld2,{|| PutMV( 'MV_X_PNC10', nGetFiV ), readGlobal(), someChange() }, 40,10,,,.F.,.T.,.F.,,.F.,,,.F. )
	oBtnFin:bWhen := {|| GetMv( 'MV_X_PNC10', .T. /* lCheck */ ) .and. nGetFiV != GetMV( 'MV_X_PNC10' ) }

	nLine += 14
	oGetIPS   := doGet( nLine, nIniHor+4, {|u| if( PCount()>0,nGetIPS:=u,nGetIPS ) }, oPanFld2, 40, 10, "@E 9,999,999.99", 'nGetIPS', 'IPI Saída', lEnable )
	oBtnIPS   := TButton():New( nLine, nIniHor+110, "Tornar Padrão",oPanFld2,{|| PutMV( 'MV_X_PNC19', nGetIPS ), readGlobal(), someChange() }, 40,10,,,.F.,.T.,.F.,,.F.,,,.F. )
	oBtnIPS:bWhen := {|| GetMv( 'MV_X_PNC19', .T. /* lCheck */ ) .and. nGetIPS != GetMV( 'MV_X_PNC19' ) }

	nLine += 14
	oGetPSL   := doGet( nLine, nIniHor+4, {|u| if( PCount()>0,nGetPSL:=u,nGetPSL ) }, oPanFld2, 40, 10, "@E 9,999,999.99", 'nGetPSL', 'Prc.s/Lucro', !lEnable )
	nLine += 14
	oGetSug   := doGet( nLine, nIniHor+4, {|u| if( PCount()>0,nGetSug:=u,nGetSug ) }, oPanFld2, 40, 10, "@E 9,999,999.99", 'nGetSug', 'Sug.Preço' )
	oGetMg1   := doGet( nLine, nIniHor+91,{|u| if( PCount()>0,nGetMg1:=u,nGetMg1 ) }, oPanFld2, 40, 10, "@R 9,999.99 %", 'nGetMg1',, !lEnable )
	oGetScI   := doGet( nLine, nIniHor+143, {|u| if( PCount()>0,nGetScI:=u,nGetScI ) }, oPanFld2, 40, 10, "@E 9,999,999.99", 'nGetScI', 'PS+IPI',!lEnable )
	oBtnTab   := TButton():New( nLine, nIniHor+227, "Aplicar",oPanFld2,{|| iif( !SD1TMP->D1_COD==cPrdAlt, priceAdjust( cGetTab, SD1TMP->D1_COD, nGetSug ), nil ),;
																			priceAdjust( cGetTab, cPrdAlt, nGetSug ),; 
																			oBrowse:LineRefresh(),; 
																			someChange() }, 30,10,,,.F.,.T.,.F.,,.F.,,,.F. )
	oBtnTab:bWhen := {|| !Empty( cGetTab ) .and. ! Round( nGetSug, 2 ) == nGetPrc .and. ( RetCodUsr() $ cMasters .or. FWIsAdmin() ) }

	if lDocEntr
		oBtnIgn := TButton():New( nLine, nIniHor+260, "Ignorar",oPanFld2,{|| checkItem(), oBrowse:LineRefresh(), someChange() }, 30,10,,,.F.,.T.,.F.,,.F.,,,.F. )
		oBtnIgn:bWhen := {|| ! SD1TMP->(EOF()) .and. ( RetCodUsr() $ cMasters .or. FWIsAdmin() ) }
	endif

	nLine += 14
	oGetPrc   := doGet( nLine, nIniHor+4, {|u| if( PCount()>0,nGetPrc:=u,nGetPrc ) }, oPanFld2, 40, 10, "@E 9,999,999.99", 'nGetPrc', 'Prc.Venda', !lEnable )
	oGetMg2   := doGet( nLine, nIniHor+91,{|u| if( PCount()>0,nGetMg2:=u,nGetMg2 ) }, oPanFld2, 40, 10, "@R 9,999.99 %", 'nGetMg2',,!lEnable )
	oGetPCI   := doGet( nLine, nIniHor+143,{|u| if( PCount()>0,nGetPCI:=u,nGetPCI ) }, oPanFld2, 40, 10, "@E 9,999,999.99", 'nGetPCI', 'PV+IPI',!lEnable )

	// Ultima compra
	nIniHor   := oSize1:GetDimension( 'CALC3', "COLINI" ) + 08
	nLine	  := oSize:GetDimension( 'CALC', "LININI" ) + 10
	oGetUPr   := doGet( nLine, nIniHor+4, {|u| if( PCount()>0,nGetUPr:=u,nGetUPr ) }, oPanFld3, 50, 10, "@E 9,999,999.99", 'nGetUPr', 'Ult.Preço', !lEnable )
	nLine     += 14
	oGetUQt   := doGet( nLine, nIniHor+4, {|u| if( PCount()>0,nGetUQt:=u,nGetUQt ) }, oPanFld3, 40, 10, "@E 9,999,999", 'nGetUQt', 'Ult.Quant.', !lEnable )
	nLine     += 14
	oGetUDt   := doGet( nLine, nIniHor+4, {|u| if( PCount()>0,dGetUDt:=u,dGetUDt ) }, oPanFld3, 40, 10,, 'dGetUDt', 'Dt.Ult.NF', !lEnable )
	nLine     += 14
	oGetUPz   := doGet( nLine, nIniHor+4, {|u| if( PCount()>0,cGetUPz:=u,cGetUPz ) }, oPanFld3, 90, 10,"@x", 'cGetUPz', 'Ult.Prazo', !lEnable )
	nLine     += 14
	oGetNF    := doGet( nLine, nIniHor+4, {|u| if( PCount()>0,cGetNF :=u,cGetNF  ) }, oPanFld3, 50, 10,"@!", 'cGetNF', 'Ult.Nota', !lEnable )
	nLine     += 14
	oGetUFo   := doGet( nLine, nIniHor+4, {|u| if( PCount()>0,cGetUFo:=u,cGetUFo ) }, oPanFld3, 90, 10,"@x", 'cGetUFo', 'Ult.Forn', !lEnable )
	nLine     += 14
	oGetUFi   := doGet( nLine, nIniHor+4, {|u| if( PCount()>0,cGetUFi:=u,cGetUFi ) }, oPanFld3, 40, 10,"@!", 'cGetUFi', 'Filial', !lEnable )

	oDlgDoc:Activate(,,,.T. /* lCentered */, bValid,,bInit)

	// Se já existir cálculo em memória, encerra e começa outro
	if MaFisFound("NF")
		MaFisEnd()
	endif

	// Se chegou a mudar de filial, resposiciona no SM0 para poder seguir com o processamento
	if cFilAnt != cFilHist
		cFilAnt := cFilHist
		FWSM0Util():setSM0PositionBycFilAnt()
	endif

	oTmp:Delete()
	FreeObj( oTmp )

	restArea( aArea )
return nil

/*/{Protheus.doc} checkDoc
FUnção para checar o documento quando o processo de formação de preços for finalizado
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 1/17/2025
@param oBrowse, object, objeto do browse
@param cFil, character, filial
@param cDoc, character, número do documento
@param cSerie, character, série do documento
@param cFornece, character, fornecedor
@param cLoja, character, loja
@param cTipo, character, tipo do documento
@return logical, lSuccess
/*/
Static function checkDoc( oBrowse, cFil, cDoc, cSerie, cFornece, cLoja, cTipo )
	
	local aArea := SD1TMP->(getArea())
	local lSuccess := .T.

	SD1TMP->( DBGoTop() )
	While ! SD1TMP->( EOF() )
		lSuccess := lSuccess .and. SD1TMP->F1_X_FPRC == 'S'
		SD1TMP->( DBSkip() )
	end

	if ! lSuccess
		lSuccess := MsgYesNo( 'Foram identificados alguns itens que não tiveram seu preço de venda revisado, '+;
		'gostaria de IGNORAR o processo de revisão e MARCAR A NOTA TODA COMO REVISADA?', " A T E N Ç Ã O ! " )
	Endif

	if lSuccess
		DBSelectArea( 'SF1' )
		SF1->( DBSetOrder( 1 ) )
		if SF1->( DBSeek( cFil + cDoc + cSerie + cFornece + cLoja + cTipo ) )
			RecLock( 'SF1', .F. )
			SF1->F1_X_FPRC := 'S'
			SF1->( MsUnlock() )
		endif
	else
		hlp( 'NAOREVISADA',;
			 'Esta nota não foi revisada por completo',;
			 'Realize a revisão de todos os itens, ajustando os preços ou ignorando-os para que o sistema entenda que a revisão foi concluída.' )
	endif

	restArea( aArea )
return lSuccess

/*/{Protheus.doc} checkItem
Função para marcar item da tabela temporária como checado quanto ao processo de formação de preços.
Protegido contra chamadas de priceAdjust() vindas de fora da tela de Formação de Preços (ex.: edição
inline do preço de tabela direto na grid principal, item 14), onde o alias SD1TMP nunca foi aberto -
nesses casos não há item de SD1TMP a marcar, então a função simplesmente não faz nada.
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 1/17/2025
/*/
static function checkItem()
	if Select( 'SD1TMP' ) > 0
		RecLock( 'SD1TMP', .F. )
		SD1TMP->F1_X_FPRC := 'S'
		SD1TMP->( MsUnlock() )
	endif
return Nil

/*/{Protheus.doc} setLucro
Atribui valor padrão conforme escolha do usuário (se for apenas para produto, se for apenas parâmetro ou ambos)
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 1/14/2025
@param cProduto, character, ID do produto
@param nDefault, numeric, índice default
@return logical, lSuccess
/*/
static function setLucro( cProduto, nDefault )

	local nX       := 0 as numeric
	local cFilHist := cFilAnt
	local nOpc     := 0 as numeric
	local lSuccess := .F. as logical

	DBSelectArea( 'SBZ' )
	SBZ->( DBSetOrder( 1 ) )		// BZ_FILIAL + BZ_COD

	DBSelectArea( 'SB1' )
	SB1->( DBSetOrder( 1 ) )		// B1_FILIAL + B1_COD

	nOpc := Aviso( 'A T E N Ç Ã O ',;
				   'Onde você gostaria de definir essa margem de lucro? Apenas para este produto? Ajustar o índice padrão '+;
				   '(quando não estiver cadastrado no produto, o sistema usa um índice padrão definido via Configurador)? Ou ajustar as duas coisas?',;
				   { 'Apenas Produto', 'Parâmetro Config.', 'Ambos' }, 3 )
	for nX := 1 to len( _aFil )
		cFilAnt := _aFil[nX]

		if nOpc == 1 .or. nOpc == 3		// Se for para alterar apenas o produto ou ambos
			
			if SBZ->( DBSeek( FWxFilial( 'SBZ' ) + cProduto ) )  .and. SBZ->( FieldPos( 'BZ_X_LUCRO' ) ) > 0 
				// Altera apenas quando o valor informado for diferente do valor existente
				if SBZ->BZ_X_LUCRO != nDefault
					RecLock( 'SBZ', .F. )
					SBZ->BZ_X_LUCRO := nDefault
					SBZ->( MsUnlock() )
					lSuccess := .T.
				endif
			elseif SB1->( DBSeek( FWxFilial( 'SB1' ) + cProduto ) ) .and. SB1->( FieldPos( 'B1_X_LUCRO' ) ) > 0
				if SB1->B1_X_LUCRO != nDefault
					RecLock( 'SB1', .F. )
					SB1->B1_X_LUCRO := nDefault
					SB1->( MsUnlock() )
					lSuccess := .T.
				endif
			endif
		endif
		
		if nOpc == 2 .or. nOpc == 3	// Se for para alterar apenas parâmetro ou ambos
			// Ajusta também conteúdo do parâmetro
			PutMV( 'MV_X_PNC05', nDefault )
			lSuccess := .T.
		endif

	next nX

	cFilAnt := cFilHist
return lSuccess

/*/{Protheus.doc} readGlobal
Função para ler informações atualizadas do conteúdo das variáveis globais
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 1/14/2025
/*/
static function readGlobal()
	nGetIPS := RetField( 'SB1', 1, FWxFilial( 'SB1' ) + SD1TMP->D1_COD, 'B1_IPI' )
	nGetLuc := getLucro( SD1TMP->D1_COD, GetMV( 'MV_X_PNC05') )
	nGetOpe := GetMV( 'MV_X_PNC06')
	nGetCSL := GetMV( 'MV_X_PNC07')
	nGetIRP := GetMV( 'MV_X_PNC08')
	nGetIna := GetMV( 'MV_X_PNC09')
	nGetFiV := GetMV( 'MV_X_PNC10')
	nGetICV := GetMV( 'MV_X_PNC18')
	nGetIPS := GetMV( 'MV_X_PNC19')
return Nil

/*/{Protheus.doc} getLucro
Obtem a margem de lucro desejada para o produto.
Sequência de utilização: Indicador de produto, Produto, Parâmetro interno MV_X_PNC05
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 26/09/2024
@param cProduto, character, ID do produto
@param nDefault, numeric, nDefault (MV_X_PNC05)
@return numeric, nIndLuc
/*/
static function getLucro( cProduto, nDefault )
	
	local nIndLuc := nDefault
	
	DBSelectArea( 'SBZ' )
	SBZ->( DBSetOrder( 1 ) )		// FILIAL + COD
	if SBZ->( DBSeek( FWxFilial( 'SBZ' ) + cProduto ) ) .and. SBZ->( FieldPos( 'BZ_X_LUCRO' ) ) > 0 .and. SBZ->BZ_X_LUCRO > 0
		nIndLuc := SBZ->BZ_X_LUCRO
	else
		DBSelectArea( 'SB1' )
		SB1->( DBSetOrder( 1 ) )		// FILIAL + COD
		if SB1->( DBSeek( FWxFilial( 'SB1' ) + cProduto ) ) .and. SB1->( FieldPos( 'B1_X_LUCRO' ) ) > 0 .and. SB1->B1_X_LUCRO > 0
			nIndLuc := SB1->B1_X_LUCRO
		endif
	endif

return nIndLuc 

/*/{Protheus.doc} priceAdjust
Função responsável pela chamada do processo de ajuste de preço na tabela
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 29/08/2024
@param cTab, character, ID da tabela que vai receber o ajuste
@param cProd, character, ID do produto
@param nPrice, numeric, valor a ser aplicado na tabela
@return logical, lSuccess
/*/
static function priceAdjust( cTab, cProd, nPrice )

	local aArea    := getArea()
	local lSuccess := .F. as logical
	local lExist   := .F. as logical
	local lPEPNC09 := ExistBlock( 'PEPNC09' )		// Ponto de entrada para permitir guardar os dados do produto antes de alterar seu preço.

	// Antes de aplicar preço, valida existência da tabela de preços
	if ! ExistCpo( 'DA0', cTab )
		hlp( 'TABELA INEXISTENTE',;
			 'A tabela de preços informada não existe ou não está cadastrada na filial atual',;
			 'Verifique se a tabela de preços informada está correta e se está cadastrada na filial atual' )
		restArea( aArea )
		Return lSuccess
	endif

	DBSelectArea( 'DA1' )
	DA1->( DBSetOrder( 1 ) )		// FILIAL + CODTAB + CODPRO
	lExist := DA1->( DBSeek( FWxFilial( 'DA1' ) + cTab + cProd ) )

	if nPrice > 0 
		// Pede confirmação do usuário quando o preço da tabela é maior do que o preço que está tentando colocar
		if lExist .and. nPrice < DA1->DA1_PRCVEN
			if ! MsgYesNo( 'O preço atual do produto é <b>R$ '+ AllTrim( Transform( DA1->DA1_PRCVEN, '@E 9,999,999.99' ) ) +'</b>, '+;
							'você está tentando alterar para um valor <b>MENOR</b>, quer continuar mesmo assim?', 'A T E N Ç Ã O !' )
				restArea( aArea )
				Return lSuccess
			endif
		endif
		
		if lPEPNC09
			// Ponto de entrada executado antes da alteração do preço do produto
			// PARAMIXB[1]: Código da tabela de preço em que está ocorrendo a alteração
			// PARAMIXB[2]: Código do produto que está tendo seu preço alterado/cadastrado
			// PARAMIXB[3]: Preço que está sendo aplicado
			// PARAMIXB[4]: Indica se será gerado um registro novo na tabela (.T.) ou se o preço está sendo alterado (.F.)
			ExecBlock( 'PEPNC09', .F., .F., { cTab, cProd, nPrice, !lExist } )
		endif

		RecLock( 'DA1', !lExist )
		if !lExist
			DA1->DA1_FILIAL := FWxFilial( 'DA1' )
			DA1->DA1_CODTAB := cTab
			DA1->DA1_CODPRO := cProd
			DA1->DA1_ITEM   := nextTbItem( cTab )
			DA1->DA1_DATVIG := dDataBase
		endif
		DA1->DA1_PRCVEN := nPrice
		DA1->DA1_ATIVO  := '1'		// 1=Ativo
		DA1->DA1_TPOPER := '4'		// 4=Todas
		DA1->DA1_QTDLOT := 999999.99
		DA1->DA1_INDLOT := '000000000999999.99  '
		DA1->DA1_MOEDA  := 1
		DA1->( MsUnlock() )
		lSuccess := .T.
	else
		hlp( 'NEGATIVO/ZERADO',;
			 'Atenção! Você está tentando atribuir um preço 0(zero) ou negativo no preço de tabela do produto',;
			 'Preço de tabela de um produto obrigatoriamente precisa ser um número positivo (maior do que zero)' )
	endif

	if lSuccess
		checkItem()
	endif

	restArea( aArea )
return lSuccess

/*/{Protheus.doc} nextTbItem
Obtem o próximo conteúdo do campo Item do cadastro de itens da tabela de preços
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 29/08/2024
@param cTab, character, ID da tabela
@return character, cItem
/*/
static function nextTbItem( cTab )
	
	local cQuery := "" as character
	local cItem  := "" as character
	
	// Query de busca do ultimo conteúdo do campo DA1_ITEM para a tabela recebida via parâmetro
	cQuery := "SELECT COALESCE(MAX( DA1_ITEM ),'"+ Replicate( '0', TAMSX3('DA1_ITEM')[1] ) +"') DA1_ITEM FROM "+ RetSqlName( 'DA1' ) +" DA1 " 
	cQuery += "WHERE DA1.DA1_FILIAL = '"+ FWxFilial( 'DA1' ) +"' "
	cQuery += "  AND DA1.DA1_CODTAB = '"+ cTab +"' "
	cQuery += "  AND DA1.D_E_L_E_T_ = ' ' "

	DBUseArea( .T., 'TOPCONN', TcGenQry(,,cQuery), 'DA1TMP', .F., .T. )
	cItem := Soma1( DA1TMP->DA1_ITEM )
	DA1TMP->( DBCloseArea() )

return cItem

/*/{Protheus.doc} getStrData
Função para definir a string com a formula do cálculo para exibição dos dados no browse
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 16/08/2024
@param cField, character, ID do campo
@return character, cStrData
/*/
static function getStrData( cField )
	local cRet := "" as character
	if cField == 'D1_VALFRE'
		cRet := '{|| '+ cField +' + VALFRT }'
	else
		cRet := '{|| '+ cField +' }'
	endif
return cRet

/*/{Protheus.doc} getAlign
Função para definir alinhamento da informação no grid
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 16/08/2024
@param cType, character, tipo de dados que o campo utiliza
@return numeric, nAlign
/*/
static function getAlign( cType )
return iif( cType $ 'C/M', 1, iif( cType == 'N', 2, 0 ) )

/*/{Protheus.doc} fMark
Função responsável pela marcação dos registros do browse de fornecedores
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 6/27/2022
@param cAlias, character, Alias que vai receber a marcação
@param lAll, logical, Indica se deve marcar todos os registros
@param oBrowse, object, Objeto gráfico do browse
/*/
Static Function fMark( cAlias, lAll, oBrowse )

	local aArea    := ( cAlias )->( GetArea() )
	local lMarca   := ( cAlias )->MARK != cMarca

	default lAll := .F.

	if lAll

		// Posiciona e marca/desmarca todos os registros da temp-table
		( cAlias )->( DBGoTop() )
		while !( cAlias )->( EOF() )
			
			// Verifica a regra e marca/desmarca todos os registros
			RecLock( ( cAlias ), .F. )
			( cAlias )->MARK := iif( lMarca, cMarca, Space(2) )
			( cAlias )->( MsUnlock() )

			( cAlias )->( DbSkip() )
		enddo
		
		RestArea( aArea )
		oBrowse:UpdateBrowse()

	else
		
		// Executa seleção apenas quando não for final de arquivo
		if ! ( cAlias )->( EOF() )
			// Altera apenas o registro posicionado
			RecLock( ( cAlias ), .F. )
			( cAlias )->MARK := iif( lMarca, cMarca, Space(2) )
			( cAlias )->( MsUnlock() )

			// Se o registro acabou ficando de fora do filtro, força refresh geral do browse
			oBrowse:LineRefresh()
			
		endif
		
	endif

return ( Nil )

/*/{Protheus.doc} fRetDia
Atualiza a label da data até onde o usuário deseja ter estoque em casa, considerando configuração interna de dia corrido ou dia útil
@type function
@version 12.1.2510
@author Jean Carlos Pandolfo Saggin
@since 02/08/2019
@param nSpinBx, numeric, tempo (em dias)
@param lNoInt, logical, indica se a função foi chamada sem interface
@return character, cEndDate
/*/
Static Function fRetDia( nSpinBx, lNoInt )
	
	Local cRet  := DtoC( Date() )
	Local nUtil := 0
	Local nAux  := 0
	
	Default lNoInt := .F.
	
	if aConfig[15] == "C"
		cRet := AllTrim( DtoC( Date() + nSpinBx ) )
	Else
		nAux  := 0
		nUtil := 0
		While nUtil < nSpinBx
			nUtil := DateWorkDay( Date(), Date() + nAux, .T., .F., .F.)
			nAux++
		EndDo
		cRet := AllTrim( DtoC( Date() + nAux ) )
	EndIf
	
	if !lNoInt
		oLblDia:CCAPTION := "dias ( até "+ cRet +" )"
		oLblDia:CtrlRefresh()
	EndIf
	
Return ( cRet )

/*/{Protheus.doc} fShowEv
Função para mostar eventos pendentes no painel de compras e permitir que o operador tome algumas ações 
referente ao assunto à partir da própria tela
@type function
@version 12.1.25
@author Jean Carlos Pandolfo Saggin
@since 02/08/2020
@param cCodPrd, character, Código do produto
/*/
Static Function fShowEv( cCodPrd )
	
	Local oBtnSai  := Nil
	Local oGrpExc  := Nil
	Local oGrpNot  := Nil
	Local aCpo     := {}
	Local aStr     := {}
	Local lInverte := .F.
	Local cMark    := GetMark()
	Local aAlter   := { "JUSTIF" }
	Local aHeaderEx := {}
	Local oBtnMod  := Nil 
	Local oBtnExc  := Nil
	Local aColPro  := {}
	Local oBtnEdt  := Nil
	Local aOption  := {}				// Opções de ações disponíveis para o operador
	local oFiltro  := Nil
	local oTblExc  as object
	
	private cFiltro := Space( 250 )
	Private oEvent  := Nil
	Private oDlgEve := Nil
	Private oItEdt1 := Nil 
    Private oItEdt2 := Nil
    Private oItEdt3 := Nil
    Private oItEdt4 := Nil
    Private oItEdt5 := Nil
    Private oItEdt6 := Nil
    Private oItEdt7 := Nil
    Private oItEdt8 := Nil
    Private oExcept := Nil
	
	Default cCodPrd := ""
	
	// Se o código do produto não veio vazio o operador está analisando os eventos de um produto específico
	if !Empty( cCodPrd )
		aAlter := {}
		Processa({|| fEvents( cCodPrd, @aColPro ) }, "Aguarde!", "Identificando eventos do produto..." ) 
	EndIf
	
	aOption := getOptions()
	
	// Define os campos do cabeçalho do grid de avisos
	aHeaderEx := {}
	aAdd( aHeaderEx, { "Filial"    , 'FILIAL', "@!", len( cFilAnt ), 0,,,"C",,"V",,} )
	aAdd( aHeaderEx, { "Data Ev."  , "DATA"  , "@D",                        08,                        00,,,"D",,"V",,} )
	aAdd( aHeaderEx, { "Produto"   , "PROD"  , "@!", TAMSX3('B1_COD')[1], 0,,,"C","SB1","V",,} )
	aAdd( aHeaderEx, { "Descricao" , "B1_DESC"      , "@!", TAMSX3('B1_DESC'    )[01], TAMSX3('B1_DESC'    )[02],,,"C",,"V",,} )
	aAdd( aHeaderEx, { "Aviso"     , "MSG"   , "@!",                        60,                        00,,,"C",,"V",,} )
	
	aStr := {}
	aAdd( aStr, { cZB6 +'_FILIAL', "C", TAMSX3(cZB6 +'_FILIAL')[01], TAMSX3(cZB6 +'_FILIAL')[02] } )
	aAdd( aStr, { cZB6 +"_DATA"  , "D", TAMSX3(cZB6 +'_DATA'  )[01], TAMSX3(cZB6 +'_DATA'  )[02] } )
	aAdd( aStr, { cZB6 +"_PROD"  , "C", TAMSX3(cZB6 +'_PROD'  )[01], TAMSX3(cZB6 +'_PROD'  )[02] } )
	aAdd( aStr, { "B1_DESC"   , "C", TAMSX3('B1_DESC'   )[01], TAMSX3('B1_DESC'   )[02] } )
	aAdd( aStr, { cZB6 +"_DTLIM" , "D", TAMSX3(cZB6 +'_DTLIM' )[01], TAMSX3(cZB6 +'_DTLIM' )[02] } )
	aAdd( aStr, { cZB6 +"_DESCO" , "C", 03, 00 } )
	aAdd( aStr, { cZB6 +"_ULTTEN", "D", TAMSX3(cZB6 +'_ULTTEN')[01], TAMSX3(cZB6 +'_ULTTEN')[02] } )
	aAdd( aStr, { "REC"+ cZB6    , "N", 7, 0 } )
	
	oTblExc := FWTemporaryTable():New( 'EXCEVE', aStr )
	oTblExc:AddIndex( '01', { 'B1_DESC' } )
	oTblExc:Create()
	
	aCpo := {}
	aAdd( aCpo, { cZB6 +'_FILIAL', "", "Filial"       , "@!" } )
	aAdd( aCpo, { cZB6 +"_DATA"  , "", "Dt.Inc."      , "@!" } )
	aAdd( aCpo, { cZB6 +"_PROD"  , "", "Codigo"       , "@!" } )
	aAdd( aCpo, { "B1_DESC"      , "", "Descricao"    , "@!" } )
	aAdd( aCpo, { cZB6 +"_DTLIM" , "", "Dt. Lim."     , "@D" } )
	aAdd( aCpo, { cZB6 +"_DESCO" , "", "Descontinuar?", "@!" } )
	aAdd( aCpo, { cZB6 +"_ULTTEN", "", "Ult.Tent."    , "@D" } )
	
	Processa( {|| fLoadExc( cCodPrd /*cProduto*/, .T. /*lNoInt*/ ) }, "Aguarde!", "Verificando exceções ativas"+ iif( !Empty( cCodPrd ), " para o produto...", "..." ) )

	DEFINE MSDIALOG oDlgEve TITLE "Notificações Pendentes" FROM 000, 000  TO 500, 1000 COLORS 0, 16777215 PIXEL
	
    @ 000, 002 GROUP oGrpNot TO 132, 500-21 PROMPT "   Eventos pendentes de análise    " OF oDlgEve COLOR 0, 16777215 PIXEL
    @ 132, 002 GROUP oGrpExc TO 248, 500-21 PROMPT "   Exceções ativas    " OF oDlgEve COLOR 0, 16777215 PIXEL
    
	// Define um filtro para poder reduzir a pesquisa de produtos do grid
	oFiltro := TGet():New( 007, 005, {|u|iif( pCount()==0,cFiltro,cFiltro:=u )},oDlgEve,150,012,"@!",,0,,,.F.,,.T.,,.F.,{|| .T. /*bWhen*/ },.F.,.F.,{|| Processa( {|| fGrdEve( cFiltro ) }, "Aguarde!", "Recarregando eventos..." ) },.F.,.F.,,'cFiltro',,,,,,,'Filtro Desc.', 1,,,,,.T. )

    // GetDados com os eventos
    oEvent  := MsNewGetDados():New( 029, 003, 131, 475, GD_UPDATE, "AllwaysTrue", "AllwaysTrue",, aAlter,, Len( aEvePen ), "AllwaysTrue", "", "AllwaysTrue", oDlgEve, aHeaderEx, iif( !Empty( cCodPrd ), aColPro, aEvePen ) )
    oEvent:bChange := {|| fStaIte() }
    // oEvent:oBrowse:SetCss( cStyle )
    oEvent:ForceRefresh()
    
    // MarkBrowse para exibição das informações dos itens que estão sendo ignorados
    oExcept := MsSelect():New( 'EXCEVE',,, aCpo, @lInverte, cMark, { 139, 004, 246, 475 })
    // oExcept:oBrowse:SetCss( cStyle )
    oExcept:oBrowse:lCanAllMark := .T.
    oExcept:oBrowse:Refresh()
    
    //@ 003, 962 BTNBMP oBtnEdt RESNAME "fwskin_edit_ico.png" SIZE 038, 038 OF oDlgEve MESSAGE "Qual ação gostaria de executar para esse evento?" ACTION MsgInfo( 'Editando registro...','Teste' ) WHEN !EXCEVE->( EOF() )
    oMenEdt := TMenu():New(0,0,0,0,.T.)
    oItEdt1 := TMenuItem():New( oDlgEve, "Produto não faz parte do M.R.P.",,,,{|| Processa({|| fRemMRP() },"Aguarde!","Alterando configurações do M.R.P. do produto")},,,,,,,,,.T.)
    oItEdt2 := TMenuItem():New( oDlgEve, "Produto foi ou será descontinuado",,,,{|| fPrdDes() },,,,,,,,,.T.)
    oItEdt3 := TMenuItem():New( oDlgEve, "Produto comprado sob demanda",,,,{|| Nil /*fPrdDem()*/ },,,,,,,,,.T.)
    oItEdt4 := TMenuItem():New( oDlgEve, "Reprogramar entrega para...",,,,{|| fRepEnt() },,,,,,,,,.T.)
    oItEdt5 := TMenuItem():New( oDlgEve, "Ignorar necessidade de compra até...",,,,{|| fIgnore() },,,,,,,,,.T.)
    oItEdt7 := TMenuItem():New( oDlgEve, "Compra não será mais atendida",,,,{|| fCanPed() },,,,,,,,,.T.)
    oItEdt8 := TMenuItem():New( oDlgEve, "Ignorar apenas desta vez",,,,{|| fIgnore( .T. /*lPontual*/) },,,,,,,,,.T.)
    oMenEdt:Add( oItEdt1 )
    oMenEdt:Add( oItEdt2 )
    oMenEdt:Add( oItEdt3 )
    oMenEdt:Add( oItEdt4 )
    oMenEdt:Add( oItEdt5 )
    oMenEdt:Add( oItEdt6 )
    oMenEdt:Add( oItEdt7 )
    oMenEdt:Add( oItEdt8 )
    oBtnEdt := TButton():New( 003, 481, " ", oDlgEve,{||Alert("Definição das ações por evento")}, 019, 019,,,.F.,.T.,.F.,,.F.,,,.F. )
    oBtnEdt:SetPopupMenu(oMenEdt)
    
    @ 378, 962 BTNBMP oBtnMod RESNAME "fwskin_edit_ico.png" SIZE 038, 038 OF oDlgEve MESSAGE "Deseja editar a exceção selecionada?" ACTION MsgInfo( 'Editando registro...','Teste' ) WHEN !EXCEVE->( EOF() )
    @ 418, 962 BTNBMP oBtnExc RESNAME "fwskin_modal_close.png" SIZE 038, 038 OF oDlgEve MESSAGE "Deseja excluir a exceção selecionada?" ACTION MsgInfo( 'Excluindo registro...','Teste exclusao' ) WHEN !EXCEVE->( EOF() )
    @ 458, 962 BTNBMP oBtnSai RESNAME "final.png" SIZE 038, 038 OF oDlgEve MESSAGE "Pressione para sair..." ACTION oDlgEve:End() WHEN .T.
    
    ACTIVATE MSDIALOG oDlgEve CENTERED
	
	oTblExc:Delete()
	
Return ( Nil )

/*/{Protheus.doc} fCanPed
Função que cancela pedidos em aberto com o fornecedor
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 12/16/2024
/*/
Static Function fCanPed()
	
	Local nPerc      := 100					// Percentual de residuo a ser eliminado
	Local cTipo      := 1					// 1-Pedido, 2-Autor.Entrega, 3-Ambos
	Local dEmisDe    := StoD( Space( 8 ) )	// Filtrar da Data de Emissao de
	Local dEmisAte   := StoD( "20491231" )	// Filtrar da Data de Emissao Ate
	Local cCodigoDe  := ""					// Número do pedido De
	Local cCodigoAte := ""					// Número do pedido Até
	Local cProdDe    := ""					// Produto De
	Local cProdAte   := Replicate( 'Z', TAMSX3("C7_FORNECE")[1] )	// Produto Até
	Local cFornDe    := ""					// Fornecedor De
	Local cFornAte   := Replicate( 'Z', TAMSX3("C7_FORNECE")[1] )	// Fornecedor Ate
	Local dDatPrfDe  := StoD( Space( 8 ) )	// Data Previsão Fornecedor De
	Local dDatPrfAte := StoD( "20491231" )	// Data Previsão Fornecedor Até
	Local cItemDe    := ""					// Item De
	Local cItemAte   := ""					// Item Até
	Local lConsEIC   := .F.					// Filtra pedido de origem do EIC
	Local cQuery     := ""					// Guarda query para consulta dos pedidos
	Local cProd      := oEvent:aCols[ oEvent:nAt ][ aScan( oEvent:aHeader, {| x | AllTrim( x[02] ) == "PROD" } ) ] 
	Local nPrd       := aScan( oEvent:aHeader, {|x| AllTrim( x[2] ) == "PROD" } )
	Local nDat       := aScan( oEvent:aHeader, {|x| AllTrim( x[2] ) == "DATA" } )
	local cFilHist   := cFilAnt
	local nEmpr      := 0 as numeric

	for nEmpr := 1 to len( _aFil )

		cEmpAnt := _aFil[nEmpr]

		// Busca os pedidos pendentes 
		cQuery := "SELECT C7.C7_NUM, C7.C7_ITEM, C7.C7_DATPRF, C7.C7_QUANT - C7.C7_QUJE EMPED, C7.C7_QUJE FROM "+ RetSqlName( 'SC7' ) +" C7 " + CEOL
		cQuery += "WHERE C7.C7_FILIAL  = '"+ FWxFilial( 'SC7' ) +"' " + CEOL 
		cQuery += "  AND C7.C7_PRODUTO = '"+ cProd +"' " + CEOL
		cQuery += "  AND C7.C7_RESIDUO <> 'S' " + CEOL
		cQuery += "  AND C7.C7_ENCER   <> 'E' " + CEOL
		cQuery += "  AND C7.C7_CONAPRO <> 'B' " + CEOL						// desconsidera se o pedido ainda estiver pendente de aprovação
		cQuery += "  AND C7.D_E_L_E_T_ = ' ' " + CEOL
		
		DBUseArea( .T., 'TOPCONN', TcGenQry( ,,cQuery ), 'PDAJUS', .F., .T. )
		
		IF !PDAJUS->( EOF() )
			
			Pergunte("MTA235",.F.)
			
			// Protege a transação de eliminação de resíduo
			BEGIN TRANSACTION 
				
				While !PDAJUS->( EOF() )
					
					cCodigoDe  := PDAJUS->C7_NUM 
					cCodigoAte := PDAJUS->C7_NUM
					cItemDe    := PDAJUS->C7_ITEM
					cItemAte   := PDAJUS->C7_ITEM
					
					Processa( {|| MA235PC(nPerc, cTipo, dEmisDe, dEmisAte, cCodigoDe, cCodigoAte, cProdDe,; 
										cProdAte, cFornDe, cFornAte, dDatPrfDe, dDatPrfAte, cItemDe, cItemAte,; 
										lConsEIC ) }, "Aguarde!","Eliminando resíduo do(s) pedido(s)..." )
					PDAJUS->( DBSkip() )
					
				EndDo
				
				// Grava justificativa no evento para que o mesmo seja desconsiderado da visualização
				openZB3()
				DbSelectArea( cZB3 )
				(cZB3)->( DBSetOrder( 1 ) )
				If DBSeek( cFilAnt + oEvent:aCols[ oEvent:nAt ][ nPrd ] + DtoS( oEvent:aCols[ oEvent:nAt ][ nDat ] ) )
					RecLock( cZB3, .F. )
					(cZB3)->(FieldPut( FieldPos( 'JUSTIF' ), "007" ))		// Data de entrega reprogramada
					(cZB3)->(FieldPut( FieldPos( 'COMPL' ), "A COMPRA NAO SERA MAIS ATENDIDA PELO FORNECEDOR" ))		// Informações complementares da reprogramação de entrega com o fornecedor
					(cZB3)->( MsUnlock() )
				EndIf
				
			END TRANSACTION
			
			fGrdEve()
			
		EndIf
		PDAJUS->( DBCloseArea() )

	Next nEmpr

	// Devolve posicionamento na empresa
	cFilAnt := cFilHist

Return ( Nil )

/*
+-----------------+-------------------------+---------------------------------+-------------------+
| Fonte: GMPAICOM | Funcao:  fStaIte        | Autor: Jean Carlos P. Saggin    |  Data: 23.11.2019 |
+-----------------+-------------------------+---------------------------------+-------------------+
| Descricao: Função para atualizar disponibilidade das ações x eventos                            | 
+-------------------------------------------------------------------------------------------------+
| Parametros recebidos: Nenhum                                                                    |
+-------------------------------------------------------------------------------------------------+
| Retorno da funcao: Nil                                                                          |
+-------------------------------------------------------------------------------------------------+  
*/
Static Function fStaIte()
	
	oItEdt1:lActive := !"COMPRA COM ATRASO" $ Upper( oEvent:aCols[ oEvent:nAT ][ aScan( oEvent:aHeader, { |x| AllTrim( x[2] ) == "MSG" } ) ] )
    oItEdt2:lActive := !"COMPRA COM ATRASO" $ Upper( oEvent:aCols[ oEvent:nAT ][ aScan( oEvent:aHeader, { |x| AllTrim( x[2] ) == "MSG" } ) ] )
    oItEdt3:lActive := !"COMPRA COM ATRASO" $ Upper( oEvent:aCols[ oEvent:nAT ][ aScan( oEvent:aHeader, { |x| AllTrim( x[2] ) == "MSG" } ) ] ) 
    oItEdt4:lActive := "COMPRA COM ATRASO" $ Upper( oEvent:aCols[ oEvent:nAT ][ aScan( oEvent:aHeader, { |x| AllTrim( x[2] ) == "MSG" } ) ] )
    oItEdt5:lActive := .T.
    oItEdt6:lActive := !"COMPRA COM ATRASO" $ Upper( oEvent:aCols[ oEvent:nAT ][ aScan( oEvent:aHeader, { |x| AllTrim( x[2] ) == "MSG" } ) ] )
    oItEdt7:lActive := "COMPRA COM ATRASO" $ Upper( oEvent:aCols[ oEvent:nAT ][ aScan( oEvent:aHeader, { |x| AllTrim( x[2] ) == "MSG" } ) ] )
    oItEdt8:lActive := .T.
	
	oDlgEve:Refresh()
	
Return ( Nil )

/*/{Protheus.doc} fRepEnt
Função para realizar reprogramação de entrega do pedido com o fornecedor
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 12/16/2024
/*/
Static Function fRepEnt()
	
	Local cProd    := oEvent:aCols[ oEvent:nAt ][ aScan( oEvent:aHeader, {| x | AllTrim( x[02] ) == "PROD" } ) ]
	Local nPrd     := aScan( oEvent:aHeader, {|x| AllTrim( x[2] ) == "PROD" } )
	lOCAL nDat     := aScan( oEvent:aHeader, {|x| AllTrim( x[2] ) == "DATA" } )
	local nFil     := aScan( oEvent:aHeader, {|x| AllTrim( x[2] ) == "FILIAL" } )
	Local cQuery   := ""
	Local aPeds    := {}
	Local nX       := 0
	Local cStlBtn  := ""
	Local oDlg     := Nil
	Local oLblDat  := Nil
	Local oDatIgn  := Nil
	Local dDatIgn  := StoD( Space( 8 ) )
	Local oTexto   := Nil
	Local cTexto   := ""
	Local oClose   := Nil
	Local oSave    := Nil
	Local lRet     := .F.
	Local cAux     := ""
	Local dAux     := Nil
	Local aLin     := {}
	Local aIte     := {}
	local cFilHist := cFilAnt as character
	local nEmpr    := 0 as numeric
	
	Private lMsErroAuto := .F.
	
	if len( _aFil ) > 0
		
		for nEmpr := 1 to len( _aFil )
			
			cFilAnt := _aFil[nEmpr]

			// Busca os pedidos pendentes 
			cQuery := "SELECT C7.C7_FILIAL, C7.C7_NUM, C7.C7_ITEM, C7.C7_DATPRF, C7.C7_QUANT - C7.C7_QUJE EMPED, C7.C7_QUJE FROM "+ RetSqlName( 'SC7' ) +" C7 " + CEOL
			cQuery += "WHERE C7.C7_FILIAL  = '"+ FWxFilial( 'SC7' ) +"' "+ CEOL 
			cQuery += "  AND C7.C7_PRODUTO = '"+ cProd +"' " + CEOL
			cQuery += "  AND C7.C7_RESIDUO <> 'S' " + CEOL
			cQuery += "  AND C7.C7_ENCER   <> 'E' " + CEOL
			cQuery += "  AND C7.C7_CONAPRO <> 'B' " + CEOL						// Desconsidera se o pedido ainda estiver pendente de aprovação
			cQuery += "  AND C7.D_E_L_E_T_ = ' ' " + CEOL
			
			DBUseArea( .T., 'TOPCONN', TcGenQry(,,cQuery), 'PDAJUS', .F., .T. )
			
			// Seta configurações dos campos do tipo data
			TcSetField( "PDAJUS","C7_DATPRF", "D" )
			
			IF !PDAJUS->( EOF() )
				aPeds := {}
				While !PDAJUS->( EOF() )
					
					if PDAJUS->C7_QUJE > 0
						MsgAlert( "O item <b>"+ PDAJUS->C7_ITEM +"</b> do pedido <b>"+ PDAJUS->C7_NUM +"</b> já "+;
								"foi entregue parcialmente, portanto não pode ter a data de entrega alterada!","Quantidade já entregue" )
					Else
						aAdd( aPeds, { PDAJUS->C7_NUM, PDAJUS->C7_ITEM, PDAJUS->C7_DATPRF, PDAJUS->EMPED, PDAJUS->C7_FILIAL } )
					EndIf
					
					PDAJUS->( DBSkip() )
				EndDo
			EndIf
			PDAJUS->( DBCloseArea() )
			
			// Verifica se retornou conteúdo da leitura do banco
			If Len( aPeds ) > 0
				
				// Define o estilo dos botões da tela que será exibida				
				cStlBtn := "QPushButton { "
				cStlBtn += " margin: 2px; "
				cStlBtn += " border-style: outset;"
				cStlBtn += " border-width: 2px;"
				cStlBtn += " border: 1px solid #C0C0C0;"
				cStlBtn += " border-radius: 5px;"
				cStlBtn += " border-color: #C0C0C0;"
				cStlBtn += " font: bold 12px Arial;"
				cStlBtn += " padding: 6px;"
				cStlBtn += "}"
				cStlBtn += "QPushButton:pressed {"
				cStlBtn += " background-color: #e6e6f9;"
				cStlBtn += " border-style: inset;"
				cStlBtn += "}"
						
				// Abre caixa de diálogo solicitando para que o operador informe um texto complementar à justificativa
				DEFINE MSDIALOG oDlg TITLE "Dados complementares" FROM 000, 000  TO 220, 400 COLORS 0, 16777215 PIXEL
				
				@ 004, 002 SAY oLblDat PROMPT "Reprog. p/" SIZE 050, 007 OF oDlg COLORS 0, 16777215 PIXEL
				@ 002, 052 MSGET oDatIgn VAR dDatIgn SIZE 056, 010 VALID dDatIgn >= Date() OF oDlg COLORS 0, 16777215 PIXEL
				
				@ 016, 002 GET oTexto VAR cTexto MEMO SIZE 198, 072 OF oDlg COLORS 0, 16777215 PIXEL
				@ 180, 322 BTNBMP oClose SIZE 038, 038 OF oDlg RESNAME "fwskin_modal_close.png" MESSAGE "Cancelar?" ACTION oDlg:End()
				oClose:SetCss( cStlBtn )	
				
				@ 180, 362 BTNBMP oSave  SIZE 038, 038 OF oDlg RESNAME "fwskin_chk_ckd.png" MESSAGE "Salvar" ACTION Processa( {|| lRet := .T., cAux := cTexto, dAux := dDatIgn, oDlg:End() },'Ok Pressed...','Continuando...')
				oSave:SetCss( cStlBtn )

				ACTIVATE MSDIALOG oDlg CENTERED
				
				// Verifica se existe alguma ação a ser tomada pelo sistema
				if lRet 
					
					If !Empty( cAux )
						
						if lRet
							
							lMsErroAuto := .F.
							
							BEGIN TRANSACTION
							
							// Percorre os pedidos encontrados alterando a data de previsão de entrega
							For nX := 1 to Len( aPeds )
								
								If lMsErroAuto
									Exit
								EndIf
								
								DBSelectArea( "SC7" )
								SC7->( DBSetOrder( 1 ) )		// C7_NUM + C7_ITEM
								If SC7->(DbSeek( aPeds[nX][5] + aPeds[nX][1] + aPeds[nX][2] ))
									
									aCab := {}
									aAdd( aCab, { "C7_FILIAL"  , SC7->C7_FILIAL } )
									aAdd( aCab, { "C7_NUM"     , SC7->C7_NUM } )
									aadd( aCab, { "C7_EMISSAO" , SC7->C7_EMISSAO })
									aadd( aCab, { "C7_FORNECE" , SC7->C7_FORNECE })
									aadd( aCab, { "C7_LOJA"    , SC7->C7_LOJA })
									aadd( aCab, { "C7_COND"    , SC7->C7_COND })
									aadd( aCab, { "C7_CONTATO" , SC7->C7_CONTATO })
									aadd( aCab, { "C7_FILENT"  , SC7->C7_FILENT })
									
									aLin := {}
									aIte := {}
									aAdd( aLin, { "C7_NUM"    , SC7->C7_NUM, Nil } )
									aAdd( aLin, { "C7_ITEM"   , SC7->C7_ITEM, Nil } )
									aAdd( aLin, { "C7_PRODUTO", SC7->C7_PRODUTO, Nil } )
									aAdd( aLin, { "C7_DATPRF" , dAux, Nil } )
									aAdd( aLin, { "C7_CONAPRO", SC7->C7_CONAPRO, Nil } )
									aAdd( aLin, { "C7_REC_WT" , SC7->(Recno()), Nil } )
								
									aAdd( aIte, aClone( aLin ) )
									lMsErroAuto := .F.
									Processa({|| MATA120( 1, aCab, aIte, 4/*nOpc*/, .F./*lShowDlg*/ ) }, "Alterando pedido "+ SC7->C7_NUM +;
												", item "+ SC7->C7_ITEM +"...","Aguarde enquanto processo as alterações no pedido...")
							
									if lMsErroAuto 
										MostraErro()
										DisarmTransaction()
									EndIf
									
								Else
									lMsErroAuto := .T.
									Exit
								EndIf
								
							Next nX
							
							// Verifica se deu tudo certo
							If !lMsErroAuto
								
								// Grava justificativa no evento para que o mesmo seja desconsiderado da visualização
								openZB3()
								DbSelectArea( cZB3 )
								(cZB3)->( DBSetOrder( 1 ) )
								If (cZB3)->(DBSeek( oEvent:aCols[oEvent:nAt][nFil] + oEvent:aCols[ oEvent:nAt ][ nPrd ] + DtoS( oEvent:aCols[ oEvent:nAt ][ nDat ] ) ))
									RecLock( cZB3, .F. )
									(cZB3)->( FieldPut( FieldPos( "JUSTIF" ), "004" ) )			// Data de entrega reprogramada
									(cZB3)->( FieldPut( FieldPos( 'COMPL'  ), cAux ) )				// Informações complementares da reprogramação de entrega com o fornecedor
									(cZB3)->( MsUnlock() )
								EndIf
								
							EndIf
							
							END TRANSACTION
							fGrdEve()
							
						EndIf 
					
					Else
						MsgStop( "O texto complementar é obrigatório! Aproveite para descrever os detalhes da ação tomada junto do seu fornecedor!","Texto complementar é obrigatório!" )
					EndIf
					
				EndIf
				
			EndIf
		
		next nEmpr
	
	endif
	
	cFilAnt := cFilHist

Return ( Nil )

/*/{Protheus.doc} fLoadExc
Carrega exceções para geração de eventos no painel de compras. Essas exceções podem ou não ser
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 21/10/2019
@param cProduto, character, ID do produto (não obrigatório)
@param lNoInt, logical, Indica se está rodando sem interface
/*/
Static Function fLoadExc( cProduto, lNoInt )
	
	Local cQuery  := ""
	Local nQtdReg := 0
	
	Default cProduto := ""
	Default lNoInt   := .F.
	
	If Select( "EXCEVE" ) > 0
		DBSelectArea( "EXCEVE" )
		EXCEVE->( DBGoTop() )
		
		// Deleta as informações da tabela temporária para recarregar os dados
		if !EXCEVE->( EOF() )
			While !EXCEVE->( EOF() )
				
				RecLock( "EXCEVE", .F. )
				EXCEVE->( DBDelete() )
				EXCEVE->( MsUnlock() )
				
				EXCEVE->( DBSkip() )
			EndDo
		EndIf
	EndIf
	
	// Comando para leitura das exceções
	cQuery := "SELECT " + CEOL
	cQuery += "  "+ cZB6 +"_PROD PROD, B1.B1_DESC DESCRI, "+ cZB6 +"_DTLIM DTLIM, "+ cZB6 +"_DESCO DESCO, "+ cZB6 +"_DATA DATA, " + CEOL
	cQuery += "  "+ cZB6 +"_ULTTEN ULTTEN, "+ cZB6 +".R_E_C_N_O_ REC"+ cZB6 +" " + CEOL
	cQuery += "FROM "+ RetSqlName( cZB6 ) +" "+ cZB6 +" " + CEOL

	cQuery += "INNER JOIN "+ RetSqlName( "SB1" ) +" B1 " + CEOL
	cQuery += " ON B1.B1_FILIAL  " + U_JSFILIAL( 'SB1', _aFil ) +" "+ CEOL 
	cQuery += "AND B1.B1_COD     = "+ cZB6 +"."+ cZB6 +"_PROD " + CEOL
	cQuery += "AND B1.B1_MSBLQL  <> '1' " + CEOL
	cQuery += "AND B1.B1_MRP     = 'S' " + CEOL
	cQuery += "AND B1.D_E_L_E_T_ = ' ' " + CEOL

	cQuery += "WHERE "+ cZB6 +"."+ cZB6 +"_FILIAL "+ U_JSFILIAL( cZB6, _aFil ) +" "+ CEOL
	cQuery += "  AND "+ cZB6 +"."+ cZB6 +"_DTLIM  >= '"+ DtoS( Date() ) +"' " + CEOL
	cQuery += "  AND "+ cZB6 +".D_E_L_E_T_ = ' ' " + CEOL
  
	cQuery += "ORDER BY "+ cZB6 +"."+ cZB6 +"_DTLIM " + CEOL
	
	TcQuery cQuery New Alias "EXCEPT"
	DBSelectArea( "EXCEPT" )
	Count to nQtdReg
	
	TcSetField( "EXCEPT", "DTLIM" , "D" )
	TcSetField( "EXCEPT", "DATA"  , "D" )
	TcSetField( "EXCEPT", "ULTTEN", "D" )
	TCSetField( 'EXCEPT', 'DESCO' ,	'L' )
	
	EXCEPT->( DBGoTop() )
	
	if !EXCEPT->( EOF() )
		
		While !EXCEPT->( EOF() )
			
			RecLock( "EXCEVE", .T. )
			EXCEVE->( FieldPut( FieldPos( cZB6 +'_DATA' ), EXCEPT->DATA ) )
			EXCEVE->( FieldPut( FieldPos( cZB6 +'_PROD' ), EXCEPT->PROD ) )
			EXCEVE->( FieldPut( FieldPos( 'B1_DESC' ), EXCEPT->DESCRI ) )
			EXCEVE->( FieldPut( FieldPos( cZB6 +'_DTLIM' ), EXCEPT->DTLIM ) )
			EXCEVE->( FieldPut( FieldPos( cZB6 +'_DESCO' ), iif( EXCEPT->DESCO, "Sim", "Não" ) ) ) 
			EXCEVE->( FieldPut( FieldPos( cZB6 +'_ULTTEN' ), EXCEPT->ULTTEN  ) )
			EXCEVE->( FieldPut( FieldPos( 'REC'+ cZB6 ), EXCEPT->( FieldGet( FieldPos( 'REC'+ cZB6 ) ) ) ) )
			EXCEVE->( MsUnlock() )
			
			EXCEPT->( DBSkip() )
		EndDo
		
	EndIf
	EXCEPT->( DBCloseArea() )
	EXCEVE->( DBGoTop() )
	
	If !lNoInt
		oExcept:oBrowse:Refresh()
		oDlgEve:Refresh()
	EndIf
	
Return ( Nil )

/*
+-----------------+-------------------------+---------------------------------+-------------------+
| Fonte: GMPAICOM | Funcao:  fGrdEve        | Autor: Jean Carlos P. Saggin    |  Data: 13.08.2019 |
+-----------------+-------------------------+---------------------------------+-------------------+
| Descricao: Função para recarregar dados do grid de eventos pendentes                            |
+-------------------------------------------------------------------------------------------------+
| Parametros recebidos: Nenhum                                                                    |
+-------------------------------------------------------------------------------------------------+
| Retorno da funcao: Nil                                                                          |
+-------------------------------------------------------------------------------------------------+  
*/
Static Function fGrdEve( cExpr )
	
	Local nLinAtu := oEvent:nAt
	
	default cExpr  := ""

	fEvents( ,, cExpr )
	oEvent:aCols := aClone( aEvePen )
	oEvent:GoTo( nLinAtu )
	oEvent:ForceRefresh() 
	oDlgEve:Refresh()
	
Return ( Nil )

/*
+-----------------+-------------------------+---------------------------------+-------------------+
| Fonte: GMPAICOM | Funcao:  CHGEVENT       | Autor: Jean Carlos P. Saggin    |  Data: 09.08.2019 |
+-----------------+-------------------------+---------------------------------+-------------------+
| Descricao: Função executada na alteração de um campo do grid                                    |
+-------------------------------------------------------------------------------------------------+
| Parametros recebidos: Nenhum                                                                    |
+-------------------------------------------------------------------------------------------------+
| Retorno da funcao: lRet ( .T.=Continua execução ou .F.=Cancela execução )                       |
+-------------------------------------------------------------------------------------------------+  
*/
User Function CHGEVENT()
	
	Local lRet    := .F.
	Local nJus    := aScan( oEvent:aHeader, {|x| AllTrim( x[02] ) == "JUSTIF" } )	 
	Local nDes    := aScan( oEvent:aHeader, {|x| AllTrim( x[02] ) == "DESCJUST" } )
	Local nPrd    := aScan( oEvent:aHeader, {|x| AllTrim( x[02] ) == "PROD" } )
	Local nDat    := aScan( oEvent:aHeader, {|x| AllTrim( x[02] ) == "DATA" } ) 
	local nFil    := aScan( oEvent:aHeader, {|x| AllTrim( x[02] ) == "FILIAL" } ) 
	Local lCom    := .F.
	Local oClose  := Nil
	Local oTexto  := Nil
	Local oSave   := Nil
	Local oDlg    := Nil
	Local oLblDat := Nil
	Local oDatIgn := Nil
	Local cAction := ""
	local aOption := {} as array
	
	Private cTexto  := ""
	Private dDatIgn := DataValida( Date() +1, .T. )
	
	// Verifica as justificativas possíveis
	aOption := getOptions()

	// Valida se a alteração está sendo feita no campo da justificativa
	If oEvent:oBrowse:ColPos() == nJus
		
		// Verifica se a justificativa precisa de complemento
		lCom    := aOption[ aScan( aOption, {|x| x[1] == &("M->"+"JUSTIF") } ) ][4]

		// Identifica a ação que o sistema deve executar ao selecionar a justificativa
		cAction := AllTrim( aOption[ aScan( aOption, {|x| x[1] == &("M->"+"JUSTIF") } ) ][3] )
		
		if lCom

			// Abre caixa de diálogo solicitando para que o operador informe um texto complementar à justificativa
			DEFINE MSDIALOG oDlg TITLE "Complemento da justificativa selecionada" FROM 000, 000  TO 220, 400 COLORS 0, 16777215 PIXEL
			
			@ 004, 002 SAY oLblDat PROMPT "Ignorar até..." SIZE 050, 007 OF oDlg COLORS 0, 16777215 PIXEL
			@ 002, 052 MSGET oDatIgn VAR dDatIgn SIZE 056, 010 OF oDlg COLORS 0, 16777215 PIXEL
			@ 016, 002 GET oTexto VAR cTexto MEMO SIZE 198, 072 OF oDlg COLORS 0, 16777215 PIXEL
			@ 180, 322 BTNBMP oClose SIZE 038, 038 OF oDlg RESNAME "fwskin_modal_close.png" MESSAGE "Cancelar?" ACTION oDlg:End()
			@ 180, 362 BTNBMP oSave  SIZE 038, 038 OF oDlg RESNAME "fwskin_chk_ckd.png" MESSAGE "Salvar" ACTION Processa( {|| lRet := .T., oDlg:End() },'Ok Pressed...','Continuando...') WHEN !Empty( cTexto )

		    ACTIVATE MSDIALOG oDlg CENTERED
		
		Else
			lRet := .T.
		EndIf
	EndIf
	
	// Verifica se existe alguma ação a ser tomada pelo sistema
	if lRet .and. !Empty( cAction )
		
		// Executa ação relacionada ao 
		Processa( {|| lRet := &( cAction ) }, 'Aguarde!','Realizando ações para melhorar a análise do produto...' )
		
		if lRet
			
			// Atualiza descrição da justificativa
			oEvent:aCols[ oEvent:nAt ][ nDes ] := AllTrim( aOption[ aScan( aOption, {|x| x[1] == &("M->"+"JUSTIF") } ) ][2] )
			openZB3()
			DbSelectArea( cZB3 )
			(cZB3)->( DBSetOrder( 1 ) )
			If DBSeek( oEvent:aCols[oEvent:nAt][nFil] + oEvent:aCols[ oEvent:nAt ][ nPrd ] + DtoS( oEvent:aCols[ oEvent:nAt ][ nDat ] ) )
				RecLock( cZB3, .F. )
				(cZB3)->( FieldPut( FieldPos( 'JUSTIF' ), &("M->"+ "JUSTIF") ) )
				(cZB3)->( MsUnlock() )
			EndIf
			
		EndIf 
	EndIf
	
Return ( lRet )

/*/{Protheus.doc} FREMMRP
Função para remover produto dos cálculos do MRP
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 10/08/2019
/*/
Static Function FREMMRP()
	
	Local nPrd  := aScan( oEvent:aHeader, {|x| AllTrim( x[2] ) == "PROD" } )
	Local nDat  := aScan( oEvent:aHeader, {|x| AllTrim( x[2] ) == "DATA" } )
	local nFil  := aScan( oEvent:aHeader, {|x| AllTrim( x[2] ) == "FILIAL" } )
	
	Private lMsErroAuto := .F.
	
	MSExecAuto({|x, y| Mata010(x, y)}, {{"B1_FILIAL", oEvent:aCols[oEvent:nAt][nFil], Nil },;
	                                    {"B1_COD"   , oEvent:aCols[oEvent:nAt][nPrd], Nil },;
	                                    {"B1_MRP"   , 'N'                           , Nil }}, 4 )
	if lMsErroAuto
		MostraErro()
	Else
		// Grava justificativa no evento para que o mesmo seja desconsiderado da visualização
		openZB3()
		DbSelectArea( cZB3 )
		(cZB3)->( DBSetOrder( 1 ) )
		If DBSeek( oEvent:aCols[oEvent:nAt][nFil] + oEvent:aCols[ oEvent:nAt ][ nPrd ] + DtoS( oEvent:aCols[ oEvent:nAt ][ nDat ] ) )
			RecLock( cZB3, .F. )
			(cZB3)->( FieldPut( FieldPos( 'JUSTIF' ), "001" ) )		// Produto desconsiderado do M.R.P.
			(cZB3)->( FieldPut( FieldPos( 'COMPL' ), "PRODUTO REMOVIDO DO M.R.P" ) )	// Informações complementares da reprogramação de entrega com o fornecedor
			(cZB3)->( MsUnlock() )
		EndIf	
	EndIf
	fGrdEve()
	
Return ( Nil )

/*
+-----------------+-------------------------+---------------------------------+-------------------+
| Fonte: GMPAICOM | Funcao:  FPRDDES        | Autor: Jean Carlos P. Saggin    |  Data: 10.08.2019 |
+-----------------+-------------------------+---------------------------------+-------------------+
| Descricao: Função para sinalizar produto para ser descontinuado assim que ficar sem estoque     |
+-------------------------------------------------------------------------------------------------+
| Parametros recebidos: Nil                                                                       |
+-------------------------------------------------------------------------------------------------+
| Retorno da funcao: lRet                                                                         |
+-------------------------------------------------------------------------------------------------+  
*/
Static Function FPRDDES()
	
	Local nPrd  := aScan( oEvent:aHeader, {| x | AllTrim( x[02] ) == "PROD" } )
	Local nDat  := aScan( oEvent:aHeader, {| x | AllTrim( x[02] ) == "DATA" } )
	local nFil  := aScan( oEvent:aHeader, {| x | AllTrim( x[02] ) == "FILIAL" } )
	
	DBSelectArea( cZB6 )
	( cZB6 )->( DbSetOrder( 1 ) )
	If !DbSeek( oEvent:aCols[oEvent:nAt][nFil] + oEvent:aCols[oEvent:nAt][nPrd]  )
		
		RecLock( cZB6, .T. )
		(cZB6)->( FieldPut( FieldPos( cZB6 +'_FILIAL' ), oEvent:aCols[oEvent:nAt][nFil] ) )
		(cZB6)->( FieldPut( FieldPos( cZB6 +'_PROD'   ), oEvent:aCols[oEvent:nAt][nPrd] ) )
		(cZB6)->( FieldPut( FieldPos( cZB6 +'_DATA'   ), Date() ) )
		(cZB6)->( FieldPut( FieldPos( cZB6 +'_DTLIM'  ), StoD( '20491231' ) ) )
		(cZB6)->( FieldPut( FieldPos( cZB6 +'_COMPL'  ), ""  ) ) 		
		(cZB6)->( FieldPut( FieldPos( cZB6 +'_ULTTEN' ), StoD( Space( 8 ) ) ) )
		(cZB6)->( FieldPut( FieldPos( cZB6 +'_DESCO'  ), .T. ) )  							// Evento referente a descontinuidade do produto

		(cZB6)->( MsUnlock() )
	EndIf
	
	// Grava justificativa no evento para que o mesmo seja desconsiderado da visualização
	openZB3()
	DbSelectArea( cZB3 )
	(cZB3)->( DBSetOrder( 1 ) )
	If DBSeek( oEvent:aCols[oEvent:nAt][nFil] + oEvent:aCols[ oEvent:nAt ][ nPrd ] + DtoS( oEvent:aCols[ oEvent:nAt ][ nDat ] ) )
		RecLock( cZB3, .F. )
		(cZB3)->( FieldPut( FieldPos( 'JUSTIF' ), "002" ) ) 			// Produto foi ou será descontinuado
		(cZB3)->( FieldPut( FieldPos( 'COMPL' ), "PRODUTO SERA DESCONTINUADO, ALIMENTADO REGISTRO DE EXCECAO ATE QUE O ESTOQUE DO MESMO SE ESGOTE" ) )	// Informações complementares da reprogramação de entrega com o fornecedor
		(cZB3)->( MsUnlock() )
	EndIf	
	
	// Valida existência da função que realiza análise e inativação do produto quando o mesmo não tem mais saldo em estoque
	if FindFunction( 'U_GMPRDDES' )
		U_GMPRDDES( oEvent:aCols[oEvent:nAt][nPrd] )
	Endif
	
	Processa( {|| fGrdEve() }, "Aguarde!", "Recarregando eventos..." )
	Processa( {|| fLoadExc() }, "Aguarde!", "Verificando exceções ativas..." )
	
Return ( Nil )

/*
+-----------------+-------------------------+---------------------------------+-------------------+
| Fonte: GMPAICOM | Funcao:  GMPRDDES       | Autor: Jean Carlos P. Saggin    |  Data: 12.08.2019 |
+-----------------+-------------------------+---------------------------------+-------------------+
| Descricao: Rotina para analisar produto sinalizado para ser descontinuado e ver se é possível   |
|            inativá-lo.                                                                          |
+-------------------------------------------------------------------------------------------------+
| Parametros recebidos: cProd                                                                     |
| cProd: Codigo do produto a ser analisado, caso não for informado código, serão analisados todos |
|        os produtos da tabela de controle de eventos cujo registro esteja sinalizado para descon-|
|        tinuidade.                                                                               |
+-------------------------------------------------------------------------------------------------+
| Retorno da funcao: Nil                                                                          |
+-------------------------------------------------------------------------------------------------+  
*/
User Function GMPRDDES( cProd )
	
	Local cQuery   := ""
	Local aAux     := {}
	Local nX       := 0
	Local cLocais  := ""
	Local cArqHtml := "\workflow\mensagem.html"
	Local cBody    := ""
	Local cTmp     := ""
	Local oFile    := Nil
	Local aUsrNot  := StrToKArr( aConfig[17], '/' )
	
	Private lMsErroAuto := .F.
	
	Default cProd := "" 
	
	// Valida existência de armazéns configurados nos parâmetros no painel de compras
	if !Empty( aConfig[16] )
		
		// Monta string referente aos armazens que serão utilizados para somatório dos saldos dos produtos
		aAux    := StrTokArr( Upper( AllTrim( aConfig[16] ) ), '/' )
		cLocais := ""
		For nX := 1 to Len( aAux )
			cLocais += PADR( AllTrim( aAux[nX] ), TAMSX3('B2_LOCAL')[01], ' ') + iif( nX == Len(aAux),'',"','" )
		Next nX
		
		DbSelectArea( cZB6 )
		(cZB6)->( DbSetOrder( 1 ) )
		
		cQuery := "SELECT " + CEOL
		cQuery += cZB6 +"."+ cZB6 +"_FILIAL, " + CEOL
		cQuery += cZB6 +"."+ cZB6 +"_PROD, B1.B1_DESC, B1.B1_UM, "+ cZB6 +".R_E_C_N_O_ REC"+ cZB6 +","
		cQuery += " "+ cZB6 +"."+ cZB6 +"_ULTTEN, SUM( COALESCE( B2.B2_QATU, 0) ) SALDO FROM "+ RetSqlName( cZB6 ) +" "+ cZB6 +" " + CEOL
		
		// Liga com cadastro de produto
        cQuery += "INNER JOIN "+ RetSqlName( 'SB1' ) +" B1 " + CEOL
        cQuery += " ON B1.B1_FILIAL  " + U_JSFILIAL( 'SB1', _aFil ) +" "+ CEOL
        cQuery += "AND B1.B1_COD     = "+ cZB6 +"."+ cZB6 +"_PROD " + CEOL
        cQuery += "AND B1.B1_MSBLQL  <> '1' " + CEOL						// Apenas produtos não bloqueados
        cQuery += "AND B1.D_E_L_E_T_ = ' ' " + CEOL
        
        // Relaciona com saldo de estoque do produto
        cQuery += "LEFT JOIN "+ RetSqlName( 'SB2' ) +" B2 " + CEOL
        cQuery += " ON B2.B2_FILIAL " + U_JSFILIAL( 'SB2', _aFil ) +" "+ CEOL
        cQuery += "AND B2.B2_COD     = B1.B1_COD " + CEOL
        cQuery += "AND B2.B2_LOCAL   IN ( '"+ cLocais +"' ) " + CEOL		// Armazéns que o painel de compras leva em consideração para compor saldo do produto
        cQuery += "AND B2.D_E_L_E_T_ = ' ' " + CEOL

        cQuery += "WHERE "+ cZB6 +"."+ cZB6 +"_FILIAL " + U_JSFILIAL( cZB6, _aFil ) +" "+ CEOL
        
        // Filtra apenas o produto que veio via parâmetro
        if !Empty( cProd )
        	cQuery += "  AND "+ cZB6 +"."+ cZB6 +"_PROD   = '"+ cProd +"' " + CEOL
        EndIf
        cQuery += "  AND "+ cZB6 +"."+ cZB6 +"_DTLIM  >= '"+ DtoS( Date() ) +"' " + CEOL	// Apenas as exceções com data limite maior ou igual a (hoje)
        cQuery += "  AND "+ cZB6 +"."+ cZB6 +"_DESCO  = 'T' " + CEOL						// Apenas os eventos que são para descontinuidade de produtos
        cQuery += "  AND "+ cZB6 +".D_E_L_E_T_ = ' ' " + CEOL  

        cQuery += "GROUP BY "+ cZB6 +"."+ cZB6 +"_FILIAL, "+ cZB6 +"."+ cZB6 +"_PROD, B1.B1_DESC, B1.B1_UM, "+ cZB6 +".R_E_C_N_O_, "+ cZB6 +"."+ cZB6 +"_ULTTEN " + CEOL
		
        TcQuery cQuery new Alias "DESC"
        DbSelectArea( 'DESC' )
        
        if !DESC->( EOF() )
        	While !DESC->( EOF() )
        		
        		if DESC->SALDO == 0
        			
        			lMsErroAuto := .F.
        			MSExecAuto({|x, y| Mata010(x, y)}, {{"B1_FILIAL", DESC->( FieldGet( FieldPos( cZB6 +'_FILIAL' ) ) ), Nil },;
					                                    {"B1_COD"   , DESC->( FieldGet( FieldPos( cZB6 +'_PROD' ) ) ), Nil },;
					                                    {"B1_MRP"   , 'N'             , Nil },;
					                                    {"B1_MSBLQL", '1'             , Nil } }, 4 )
					if lMsErroAuto .and. !Empty( cProd )
						MostraErro()
					Elseif lMsErroAuto
						ConOut( 'GMPRDDES - '+ DtoC( Date() ) + ' - ' + Time() + ' - Erro durante execauto para inativacao do produto codigo '+ DESC->( FieldGet( FieldPos( cZB6 +'_PROD' ) ) ) )
					EndIf
					
        		ElseIf StoD( DESC->( FieldGet( FieldPos( cZB6 +'_ULTTEN' ) ) ) ) < ( Date() - 30 )			// Verifica se o último aviso de que o produto está sendo inativado foi enviado a mais de 30 dias
        			
        			if Len( aUsrNot ) > 0
        				
        				For nX := 1 to Len( aUsrNot )
        				
		        			cBody := ""
							cTmp  := ""
							oFile := FWFileReader():New( cArqHtml )
							if oFile:Open()
								// Percorre todo o arquivo e joga o conteúdo de cada linha em variável temporária
								While oFile:hasLine()
									cBody += AllTrim( oFile:GetLine( .T. ) )
								EndDo
								// Fecha arquivo após processamento
								oFile:Close()
							EndIf
		        			
		        			if !Empty( cBody )
											
								cBody := StrTran( cBody, '%NOTIFICACAO%', OemToAnsi( 'DESCONTINUIDADE DO PRODUTO '+ AllTrim( DESC->B1_DESC ) + ' ( '+ AllTrim( DESC->( FieldGet( FieldPos( cZB6 +'_PROD' ) ) ) ) +' ) ' ) )
								cBody := StrTran( cBody, '%MENSAGEM%', OemToAnsi( "O produto "+ AllTrim( DESC->B1_DESC ) + ' ( '+ AllTrim( DESC->( FieldGet( FieldPos( cZB6 +'_PROD' ) ) ) ) +;
								                 ' ) foi sinalizado como descontinuado, entretanto, ainda consta(m) ' + AllTrim( Transform( DESC->SALDO, '@E 9,999,999.99' ) ) +;
								                 ' ' + DESC->B1_UM + ' desse produto em estoque! Evite que esse produto se torne obsoleto realizando campanhas de venda ou aumentando a divulgação!' ) )
								
							EndIf
							
							if !Empty( cBody ) .and. FindFunction( 'U_GMGERNOT' ) .and. !Empty( aUsrNot[nX] )
								U_GMGERNOT( Lower( aUsrNot[nX] ), Upper( 'DESCONTINUIDADE DO PRODUTO '+ AllTrim( DESC->B1_DESC ) ), cBody )
							EndIf
							
							FreeObj( oFile )
							
						Next nX
						
					EndIf
					
					// Grava data da última tentativa de inativação do produto
        			DbSelectArea( cZB6 )
        			(cZB6)->( DbGoTo( DESC->( FieldGet( FieldPos( 'REC'+ cZB6 ) ) ) ) )
        			RecLock( cZB6, .F. )
        			(cZB6)->( FieldPut( FieldPos( cZB6 +'_ULTTEN' ), Date() ) )
        			(cZB6)->( MsUnlock() )
        			
        		EndIf
        		
        		DESC->( DbSkip() )
        	EndDo
        EndIf
		
		DESC->( DbCloseArea() )
		
	EndIf
		  
Return ( Nil )

/*
+-----------------+-------------------------+---------------------------------+-------------------+
| Fonte: GMPAICOM | Funcao:  fLegenda       | Autor: Jean Carlos P. Saggin    |  Data: 01.08.2019 |
+-----------------+-------------------------+---------------------------------+-------------------+
| Descricao: Função para exibição de legendas do painel de compras                                |
+-------------------------------------------------------------------------------------------------+
| Parametros recebidos: nenhum                                                                    |
+-------------------------------------------------------------------------------------------------+
| Retorno da funcao: Nil                                                                          |
+-------------------------------------------------------------------------------------------------+  
*/
Static Function fLegenda()
	
	Local cTitulo := ""
	Local aCores  := {}
	
	if IsInCallStack( "fPedFor" )			// Itens de pedidos pendentes
		aCores := {{ 'BR_VERDE'     , "Item liberado"   		},;
					{ 'BR_AZUL'		, "Aguardando aprovação"	}}
		cTitulo := OemtoAnsi("Itens de pedidos pendentes")
	Else									// Legenda da janela principal
		aCores := { { LG_CRITICO, "Itens críticos"   		},;
					{ LG_ALTO  	, "Itens de alto giro"		},;
					{ LG_MEDIO	, "Itens de médio giro"		},; 
					{ LG_BAIXO	, "Itens de baixo giro" 	},;
					{ LG_SEMGIRO, "Itens sem giro"		 	},; 
					{ LG_SOLICIT, "Itens por solicitação"   }}											
		
		cTitulo := OemtoAnsi("Legenda dos Produtos")	
	EndIf										
	BrwLegenda( cTitulo, "Legendas", aCores)
	
Return ( Nil )

/*/{Protheus.doc} fPedFor
Função para exibição dos pedidos em aberto por fornecedor ou produto
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 8/1/2019
@param nOpc, numeric, 1=Pedido por fornecedor ou 2=Pedido por Item
/*/
Static Function fPedFor( nOpc )
	
	Local oBtnFec
	Local oGetDes
	Local cGetDes   := aColPro[ oBrwPro:nAt ][ nPosDes ]
	Local oGetPrd
	Local cGetPrd   := aColPro[ oBrwPro:nAt ][ nPosPrd ]
	Local oLblPrd   := 0
	Local aRadTip   := { "Produto Selecionado", "Tudo" }
	Local oRadTip   as object
	Local oLblTip   as object
	Local oLblForn  as object
	Local oGetForn  as object
	Local cGetForn  := Space( TAMSX3('A2_NOME')[1] )
	Local oLblProd  as object
	Local oGetProd  as object
	Local cGetProd  := Space( TAMSX3('B1_DESC')[1] )
	Local oBtnSrc   as object
	Local oBtnVis   as object
	Local oBtnAlt   as object
	Local aSize     := MsAdvSize()
	Local nDlgHei   := aSize[06] * 0.9
	Local nDlgWid   := aSize[05] * 0.9
	Local nAreaHei  := ( aSize[06] / 2 ) * 0.9
	Local nAreaWid  := ( aSize[05] / 2 ) * 0.9
	Local nBtnRow   := 0 as numeric
	Local nX        := 0
	Local aHeaderEx := {}
	Local aFields   := {"C7_FILIAL", "C7_FILENT", "NUMERO","C7_ITEM","C7_PRODUTO","B1_DESC","C7_QUANT","SALDO","C7_PRECO","C7_TOTAL","C7_EMISSAO","C7_DATPRF","C7_FORNECE","C7_LOJA","A2_NOME","USRNOME"}
	Local aAlter    := {}
	Local cTitulo   := "Pedidos em aberto"
	Local oBtnLeg   := Nil
	local oBtnImp   as object
	local oBtnMail  as object
	Local oBtnExc   as object
	local nPosBtn   := 0 as numeric
	local lEnvPed   := AllTrim(SuperGetMv( "MV_ENVPED",, '0')) $ '1|2'
	local lDelOk    := .F. as logical
	local bExcluir  := {|| iif( Len(oGrid:aCols) > 0, lDelOk := ( fExcPed( oGrid:aCols[oGrid:nAt][ColPos(oGrid,'C7_FILIAL')],;
							oGrid:aCols[oGrid:nAt][ColPos(oGrid,'NUMERO')] ) .or. lDelOk ), Nil) }
	
	Private aColsEx := {}
	Private oGrid   := Nil
	Private oDlgPed := Nil
	Private nRadTip := 1 as numeric		// 1=Produto Selecionado (default) ou 2=Tudo
	
	default nOpc := 2		// Por item

	cTitulo += iif( nOpc == 1, ' com o fornecedor '+;
	           AllTrim( RetField( 'SA2', 1, xFilial( 'SA2' ) + aColPro[ oBrwPro:nAt ][ nPosFor ] + aColPro[ oBrwPro:nAt ][ nPosLoj ], 'A2_NOME' )),;
	           ' referente ao produto' )
	
	// Define campo de legenda manualmente
	aAdd( aHeaderEx, { " ","LEGENDA", "@BMP",02, 00, ".F.","", "C", "", "V" ,"" , "","","V" } )

	// Define as configurações dos campos do grid
  	For nX := 1 to Len(aFields)
        if aFields[nX] == "SALDO"
        	aAdd( aHeaderEx, { 'Saldo', "SALDO", "@E 999,999.99", 11, 2, , , "N", ,"V", , } )
        ElseIf aFields[nX] == "NUMERO"
        	aAdd( aHeaderEx, { 'Numero', "NUMERO", "@!", 06, 0, , , "C", ,"V", , } )
        ElseIf aFields[nX] == "USRNOME"
        	aAdd( aHeaderEx, { 'Usuário', "USRNOME", "@!", 20, 0, , , "C", ,"V", , } )
		else
			aAdd( aHeaderEx, { AllTrim( GetSX3Cache( aFields[nX], 'X3_TITULO' ) ),;
							   GetSX3Cache( aFields[nX], 'X3_CAMPO' ),;
							   GetSX3Cache( aFields[nX], 'X3_PICTURE' ),;
							   GetSX3Cache( aFields[nX], 'X3_TAMANHO' ),;
							   GetSX3Cache( aFields[nX], 'X3_DECIMAL' ),;
							   GetSX3Cache( aFields[nX], 'X3_VALID' ),;
							   GetSX3Cache( aFields[nX], 'X3_USADO' ),;
							   GetSX3Cache( aFields[nX], 'X3_TIPO' ),;
							   GetSX3Cache( aFields[nX], 'X3_F3' ),;
							   GetSX3Cache( aFields[nX], 'X3_CONTEXT' ),;
							   GetSX3Cache( aFields[nX], 'X3_CBOX' ),;
							   GetSX3Cache( aFields[nX], 'X3_RELACAO' ) } )
        EndIf
    Next nX
	
	DEFINE MSDIALOG oDlgPed TITLE cTitulo FROM 000, 000  TO nDlgHei, nDlgWid COLORS 0, 16777215 PIXEL

	nBtnRow := nAreaHei - 40

    oGrid := MsNewGetDados():New( 048, 002, nBtnRow-4, nAreaWid-010, GD_UPDATE, "AllwaysTrue", "AllwaysTrue", "", aAlter,, Len( aColsEx ),;
	 "AllwaysTrue", "", "AllwaysTrue", oDlgPed, aHeaderEx, aColsEx )
    
    @ 004, 002 SAY oLblPrd PROMPT "Produto: " SIZE 035, 007 OF oDlgPed COLORS 0, 16777215 PIXEL
    @ 002, 043 MSGET oGetPrd VAR cGetPrd SIZE 059, 012 OF oDlgPed WHEN .F. COLORS 0, 16777215 PIXEL
    @ 002, 104 MSGET oGetDes VAR cGetDes SIZE 214, 012 OF oDlgPed WHEN .F. COLORS 0, 16777215 PIXEL
    
	// Filtro: Produto Selecionado (padrão, mantém o comportamento atual) ou Tudo (abre o filtro e
	// permite pesquisar por fornecedor e/ou produto, trazendo todos os pedidos em aberto)
	@ 002, 325 SAY oLblTip PROMPT "Filtro" SIZE 030, 007 OF oDlgPed COLORS 0, 16777215 PIXEL
	oRadTip := TRadMenu():New( 004, 358, aRadTip, , oDlgPed, , , , , , , , 138, 013, , , , .T. )
	oRadTip:bSetGet := {|u| iif( pCount()==0, nRadTip, nRadTip := u ) }
	oRadTip:bChange := {|| iif( nRadTip == 1,;
	                            ( cGetForn := Space( TAMSX3('A2_NOME')[1] ), cGetProd := Space( TAMSX3('B1_DESC')[1] ) ),;
	                            Nil ),;
	                       oGetForn:Refresh(),;
	                       oGetProd:Refresh(),;
	                       oDlgPed:Refresh(),;
	                       fPedPen( .F., nOpc, aColPro[ oBrwPro:nAt ][ nPosPrd ], nRadTip == 2, cGetForn, cGetProd ) }

	@ 020, 002 SAY oLblForn PROMPT "Pesquise pelo fornecedor..." SIZE 150, 007 OF oDlgPed PIXEL
	@ 030, 002 MSGET oGetForn VAR cGetForn SIZE 150, 012 OF oDlgPed PIXEL
	oGetForn:bWhen := {|| nRadTip == 2 }

	@ 020, 165 SAY oLblProd PROMPT "Pesquise por um produto..." SIZE 150, 007 OF oDlgPed PIXEL
	@ 030, 165 MSGET oGetProd VAR cGetProd SIZE 150, 012 OF oDlgPed PIXEL
	oGetProd:bWhen := {|| nRadTip == 2 }

	@ 030, 328 BUTTON oBtnSrc PROMPT "Pesquisar" SIZE 060, 014 OF oDlgPed ACTION Processa( {|| fPedPen( .F., nOpc, aColPro[ oBrwPro:nAt ][ nPosPrd ], nRadTip == 2, cGetForn, cGetProd ) }, 'Aguarde!','Buscando pedidos...' ) PIXEL
	oBtnSrc:bWhen := {|| nRadTip == 2 }

	// Barra de botões inferior: alinhados horizontalmente em uma única linha, 40 pixels acima do
	// limite inferior do diálogo. Ordem da direita para a esquerda: Fechar, Imprimir, Excluir,
	// Alterar, Visualizar, [Enviar E-mail, quando habilitado] e Legenda
	nPosBtn := nAreaWid - 010 - 037
	@ nBtnRow, nPosBtn BUTTON oBtnFec  PROMPT "&Fechar"   SIZE 037, 012 OF oDlgPed ACTION Eval( {|| oDlgPed:End(),;
																								  iif( lDelOk, fAtuLinPed( cGetPrd, '1', agrSaldo( oGrid, 'C7_FILIAL' ) ), Nil ) } ) PIXEL

	nPosBtn -= 039
	@ nBtnRow, nPosBtn BUTTON oBtnImp  PROMPT "&Imprimir" SIZE 037, 012 OF oDlgPed ACTION iif( Len(oGrid:aCols) > 0, GMPCPRINT( oGrid:aCols[oGrid:nAt][ColPos(oGrid,'C7_FILIAL')],;
																															oGrid:aCols[oGrid:nAt][ColPos(oGrid,'NUMERO')] ), Nil) PIXEL

	nPosBtn -= 039
	@ nBtnRow, nPosBtn BUTTON oBtnExc  PROMPT "&Excluir"  SIZE 037, 012 OF oDlgPed ACTION Eval( bExcluir ) PIXEL
	oBtnExc:bWhen := {|| Len(oGrid:aCols) > 0 }

	nPosBtn -= 062
	@ nBtnRow, nPosBtn BUTTON oBtnAlt  PROMPT "&Alterar" SIZE 060, 012 OF oDlgPed ACTION iif( Len(oGrid:aCols) > 0, ( pilotA120( oGrid:aCols[oGrid:nAt][ColPos(oGrid,'C7_FILIAL')],;
																									   oGrid:aCols[oGrid:nAt][ColPos(oGrid,'NUMERO')], 4 /* nOpcX - Alterar */ ),;
																									   fPedPen( .F., nOpc, aColPro[ oBrwPro:nAt ][ nPosPrd ], nRadTip == 2, cGetForn, cGetProd ) ), Nil ) PIXEL
	oBtnAlt:bWhen := {|| Len(oGrid:aCols) > 0 }

	nPosBtn -= 062
	@ nBtnRow, nPosBtn BUTTON oBtnVis  PROMPT "&Visualizar" SIZE 060, 012 OF oDlgPed ACTION iif( Len(oGrid:aCols) > 0, pilotA120( oGrid:aCols[oGrid:nAt][ColPos(oGrid,'C7_FILIAL')],;
																										oGrid:aCols[oGrid:nAt][ColPos(oGrid,'NUMERO')], 2 /* nOpcX - Visualizar */ ), Nil ) PIXEL
	oBtnVis:bWhen := {|| Len(oGrid:aCols) > 0 }

	if lEnvPed
		nPosBtn -= 047
		@ nBtnRow, nPosBtn BUTTON oBtnMail PROMPT "&Enviar E-mail" SIZE 045, 012 OF oDlgPed ACTION sndMail( oGrid:aCols[oGrid:nAt][ColPos(oGrid,'NUMERO')] ) PIXEL
	endif

	nPosBtn -= 039
	@ nBtnRow, nPosBtn BUTTON oBtnLeg  PROMPT "&Legenda"  SIZE 037, 012 OF oDlgPed ACTION fLegenda() PIXEL
    
    ACTIVATE MSDIALOG oDlgPed CENTERED ON INIT ;
	Processa( {|| fPedPen( .F./*lNoInt*/, nOpc, aColPro[ oBrwPro:nAt ][ nPosPrd ] /*cProd*/ ) }, 'Aguarde!','Buscando pedidos não atendidos!' )

	SetKey( K_ALT_X, {|| fMarkPro() } ) 
	SetKey( VK_F4, {|| Processa( {|| U_JSSUPPLY( /* lForce */ ) }, 'Aguarde!','Analisando dados do MRP...' ) } )
	SetKey( VK_F5, {|| Processa( {|lEnd| fLoadInf(,,@lEnd) }, 'Aguarde!','Analisando dados do MRP...', .T. ) } )
	SetKey( VK_F12, {|| fManPar() } )
	SetKey( VK_F7, {|| rotProd() } )

Return ( Nil )


/*/{Protheus.doc} fSolPend
Função para exibição das solicitações de compra abertas por produto
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 16/04/2025
/*/
Static Function fSolPend()
	
	Local oBtnFec
	Local oGetDes
	Local cGetDes   := aColPro[ oBrwPro:nAt ][ nPosDes ]
	Local oGetPrd
	Local cGetPrd   := aColPro[ oBrwPro:nAt ][ nPosPrd ]
	Local oLblPrd   := 0
	Local nX        := 0
	Local aHeaderEx := {}
	Local aFields   := {"C1_FILIAL", "C1_FILENT", "C1_NUM","C1_ITEM","C1_QUANT","SALDO","C1_VUNIT","C1_EMISSAO","C1_DATPRF","C1_SOLICIT"}
	Local aAlter    := {}
	Local cTitulo   := "Solicitações do produto em aberto"
	Local oBtnLeg   := Nil
	Local oBtnExc   as object
	local nPosBtn   := 0 as numeric
	local lDelOk    := .F. as logical
	local bExcluir  := {|| lDelOk := ( a110Del( aColsEx[oGrid:nAt][aScan(aHeaderEx, {|x| AllTrim(x[2]) == 'C1_FILIAL' })],;
									aColsEx[oGrid:nAt][aScan(aHeaderEx, {|x| AllTrim(x[2]) == 'C1_NUM' })] ) .or. lDelOk ),;
							aColsEx := getSolic( aColPro[ oBrwPro:nAt ][ nPosPrd ] /*cProd*/ ),;
							oGrid:aCols := aClone( aColsEx ),;
							oGrid:ForceRefresh() }
	
	Private aColsEx := {}
	Private oGrid   := Nil
	Private oDlgPed := Nil

	// Define campo de legenda manualmente
	aAdd( aHeaderEx, { " ","LEGENDA", "@BMP",02, 00, ".F.","", "C", "", "V" ,"" , "","","V" } )

	// Define as configurações dos campos do grid
  	For nX := 1 to Len(aFields)
        if aFields[nX] == "SALDO"
        	aAdd( aHeaderEx, { 'Saldo', "SALDO", "@E 999,999.99", 11, 2, , , "N", ,"V", , } )
        ElseIf aFields[nX] == "C1_SOLICIT"
        	aAdd( aHeaderEx, { 'Solicitante', "C1_SOLICIT", "@!", 20, 0, , , "C", ,"V", , } )
		else
			aAdd( aHeaderEx, { AllTrim( GetSX3Cache( aFields[nX], 'X3_TITULO' ) ),;
							   GetSX3Cache( aFields[nX], 'X3_CAMPO' ),;
							   GetSX3Cache( aFields[nX], 'X3_PICTURE' ),;
							   GetSX3Cache( aFields[nX], 'X3_TAMANHO' ),;
							   GetSX3Cache( aFields[nX], 'X3_DECIMAL' ),;
							   GetSX3Cache( aFields[nX], 'X3_VALID' ),;
							   GetSX3Cache( aFields[nX], 'X3_USADO' ),;
							   GetSX3Cache( aFields[nX], 'X3_TIPO' ),;
							   GetSX3Cache( aFields[nX], 'X3_F3' ),;
							   GetSX3Cache( aFields[nX], 'X3_CONTEXT' ),;
							   GetSX3Cache( aFields[nX], 'X3_CBOX' ),;
							   GetSX3Cache( aFields[nX], 'X3_RELACAO' ) } )
        EndIf
    Next nX

	DEFINE MSDIALOG oDlgPed TITLE cTitulo FROM 000, 000  TO 300, 1000 COLORS 0, 16777215 PIXEL

    oGrid := MsNewGetDados():New( 018, 002, 134, 500, GD_UPDATE, "AllwaysTrue", "AllwaysTrue", "", aAlter,, Len( aColsEx ),;
	 "AllwaysTrue", "", "AllwaysTrue", oDlgPed, aHeaderEx, aColsEx )

    @ 004, 002 SAY oLblPrd PROMPT "Produto: " SIZE 035, 007 OF oDlgPed COLORS 0, 16777215 PIXEL
    @ 002, 043 MSGET oGetPrd VAR cGetPrd SIZE 059, 012 OF oDlgPed WHEN .F. COLORS 0, 16777215 PIXEL
    @ 002, 104 MSGET oGetDes VAR cGetDes SIZE 214, 012 OF oDlgPed WHEN .F. COLORS 0, 16777215 PIXEL

	nPosBtn := 500 - 120
    @ 136, nPosBtn BUTTON oBtnLeg  PROMPT "&Legenda"  SIZE 038, 012 OF oDlgPed ACTION fLegenda() PIXEL
	nPosBtn+= 40

	@ 136, nPosBtn BUTTON oBtnExc  PROMPT "&Excluir"  SIZE 037, 012 OF oDlgPed ACTION Eval( bExcluir ) PIXEL
	oBtnExc:bWhen := {|| Len(oGrid:aCols) > 0 }
	nPosBtn += 39

    @ 136, nPosBtn BUTTON oBtnFec  PROMPT "&Fechar"   SIZE 038, 012 OF oDlgPed ACTION Eval( {|| oDlgPed:End(),;
																								  iif( lDelOk, fAtuLinPed( cGetPrd, '2', agrSaldo( oGrid, 'C1_FILIAL' ) ), Nil ) } ) PIXEL
    
    ACTIVATE MSDIALOG oDlgPed CENTERED ON INIT ;
	Processa( {|| aColsEx := getSolic( aColPro[ oBrwPro:nAt ][ nPosPrd ] /*cProd*/ ),;
				 oGrid:aCols := aClone( aColsEx ),;
				 oGrid:ForceRefresh() }, 'Aguarde!','Buscando solicitações não atendidas...' )

	SetKey( K_ALT_X, {|| fMarkPro() } ) 
	SetKey( VK_F4, {|| Processa( {|| U_JSSUPPLY( /* lForce */ ) }, 'Aguarde!','Analisando dados do MRP...' ) } )
	SetKey( VK_F5, {|| Processa( {|lEnd| fLoadInf(,,@lEnd) }, 'Aguarde!','Analisando dados do MRP...', .T. ) } )
	SetKey( VK_F12, {|| fManPar() } )
	SetKey( VK_F7, {|| rotProd() } )

Return ( Nil )

/*/{Protheus.doc} a110Del
Função para deletar solicitação de compra
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 5/5/2025
@param cNum, character, Numero da solicitação
@return logical, lSuccess
/*/
static function a110Del( cFil, cNum )
	
	local lSuccess  := .F. as logical

	Private aRotina    := FWLoadMenuDef( 'MATA110' )
	Private l110Auto   := .T.
	Private INCLUI     := .F.
	Private ALTERA     := .F.
	Private lAlcSolCtb := SuperGetMv( 'MV_APRSCEC', .F., .F. )
	Private lGeraSCR   := SuperGetMv( 'MV_APROVSC', .F., .F. )
	Private cGrpAprov  := SuperGetMv( 'MV_APGRDFL', .F., "" )

	DBSelectArea( 'SC1' )
	SC1->( DBSetOrder( 1 ) )
	if SC1->( DBSeek( cFil + cNum ) )
		If MsgYesNo( 'Está certo(a) de que gostaria de excluir a solicitação número '+ cNum +'?', 'A T E N Ç Ã O !' )
			lSuccess := A110Deleta( 'SC1', SC1->( Recno() ), 5, .F. /* lCopia */, .F. /* lWhenGet */, .F. /* lVisual */ )
		endif
	endif
return lSuccess

/*/{Protheus.doc} getSolic
Função para obter as solicitações que estão pendentes de serem atendidas referente ao produto selecionado
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 4/16/2025
@param cProduto, character, ID do produto
@return array, aColsEx
/*/
static function getSolic( cProduto )

	Local cQuery := "" as character
	local aColsEx := {} as array
	
	aColsEx := {}

	cQuery += "SELECT C1.C1_FILIAL, C1.C1_FILENT, C1.C1_NUM, C1_ITEM, SUM( C1.C1_QUANT ) C1_QUANT, SUM(C1.C1_QUANT - C1.C1_QUJE) SALDO, C1.C1_VUNIT, " + CEOL
	cQuery += "       C1.C1_DATPRF, C1.C1_EMISSAO, C1.C1_SOLICIT " + CEOL
	cQuery += "FROM "+ RetSqlName( 'SC1' ) +" C1 " + CEOL
	
	cQuery += "INNER JOIN "+ RetSqlName( 'SB1' ) +" B1 "+ CEOL
	cQuery += " ON B1.B1_FILIAL  "+ U_JSFILIAL( "SB1", _aFil ) +" "+ CEOL
	cQuery += "AND B1.B1_COD     = C1.C1_PRODUTO " + CEOL
	cQuery += "AND B1.D_E_L_E_T_ = ' ' " + CEOL
	
    cQuery += "WHERE C1.C1_FILIAL  = '"+ FWxFilial( 'SC1' ) +"' "
	cQuery += "  AND C1.C1_FILENT     "+ U_JSFILIAL( 'SC1', _aFil ) +" "+ CEOL
    cQuery += "  AND C1.C1_PRODUTO = '"+ cProduto +"' " + CEOL
    cQuery += "  AND C1.C1_RESIDUO <> 'S' " + CEOL
    cQuery += "  AND C1.C1_PEDIDO  = '"+ Space( TAMSX3( 'C1_PEDIDO' )[1] ) +"' " + CEOL
    cQuery += "  AND C1.D_E_L_E_T_ = ' ' " + CEOL
    
    cQuery += "GROUP BY C1.C1_FILIAL, C1.C1_FILENT,C1.C1_NUM, C1.C1_ITEM, C1.C1_VUNIT, C1.C1_DATPRF, C1.C1_EMISSAO, C1.C1_SOLICIT " + CEOL
    cQuery += "ORDER BY C1.C1_FILIAL, C1.C1_FILENT,C1.C1_DATPRF, C1.C1_NUM " + CEOL
    
	MPSysOpenQuery( cQuery, "PEDTMP" )
	
	// Seta o tipo de conteúdo dos campos quando for data
    TcSetField( 'PEDTMP', 'C1_DATPRF' , 'D' )
	TcSetField( 'PEDTMP', 'C1_EMISSAO', 'D' )
	
	PEDTMP->( DbGoTop() )
	
	If !PEDTMP->( EOF() )
		While !PEDTMP->( EOF() )
			
			aAdd( aColsEx, { iif( PEDTMP->C1_QUANT == PEDTMP->SALDO, "BR_VERDE", "BR_AZUL" ),;
							 PEDTMP->C1_FILIAL,;
							 PEDTMP->C1_FILENT,;
			                 PEDTMP->C1_NUM,;	
			                 PEDTMP->C1_ITEM,;
			                 PEDTMP->C1_QUANT,;
			                 PEDTMP->SALDO,;
			                 PEDTMP->C1_VUNIT,;
							 PEDTMP->C1_EMISSAO,;
			                 PEDTMP->C1_DATPRF,;
			                 UsrRetName( PEDTMP->C1_SOLICIT ),;
			                 .F.} )
			
			PEDTMP->( DbSkip() )
			
		EndDo
	EndIf
	PEDTMP->( DbCloseArea() )

return aColsEx

/*/{Protheus.doc} orderDel
FUnção para eliminação completa do pedido de compra
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 2/18/2025
@param cFil, character, Filial do pedido
@param cPedido, character, ID do pedido
@return logical, lSuccess
/*/
static function orderDel( cFil, cPedido )
	
	local lSuccess := .F. as logical
	local aCab     := {} as array
	local aItens   := {} as array
	local aLine    := {} as array
	local cFilHist := cFilAnt

	Private lMsErroAuto := .F. as logical

	cFilAnt := cFil

	DBSelectArea( 'SC7' )
	SC7->( DBSetOrder( 1 ) )
	if SC7->( DBSeek( FWxFilial( 'SC7' ) + cPedido ) )
		
		aAdd( aCab, { "C7_FILIAL", SC7->C7_FILIAL, Nil } )
		aAdd( aCab, { "C7_NUM", SC7->C7_NUM, Nil } )
		aAdd( aCab, { "C7_EMISSAO", SC7->C7_EMISSAO, Nil } )
		aAdd( aCab, { "C7_FORNECE", SC7->C7_FORNECE, Nil } )
		aAdd( aCab, { "C7_LOJA", SC7->C7_LOJA, Nil } )
		aAdd( aCab, { "C7_COND", SC7->C7_COND, Nil } )
		aAdd( aCab, { "C7_CONTATO", SC7->C7_CONTATO, Nil } )
		aAdd( aCab, { "C7_FILENT", SC7->C7_FILENT, Nil } )

		While ! SC7->( EOF() ) .and. SC7->C7_FILIAL + SC7->C7_NUM == FWxFilial( 'SC7' ) + cPedido
			
			aAdd( aLine, { "C7_ITEM", SC7->C7_ITEM, Nil } )
			aAdd( aLine, { "C7_PRODUTO", SC7->C7_PRODUTO, Nil } )
			aAdd( aLine, { "C7_QUANT", SC7->C7_QUANT, Nil } )
			aAdd( aLine, { "C7_PRECO", SC7->C7_PRECO, Nil } )
			aAdd( aLine, { "C7_REC_WT", SC7->(Recno()), Nil } )
			aAdd( aItens, aCLone( aLine ) )
			aLine := {}

			SC7->( DBSkip() )
		end

		if len( aCab ) > 0 .and. len( aItens ) > 0
			lMsErroAuto := .F.
			MSExecAuto({|a,b,c,d,e| MATA120(a,b,c,d,e)},1,aCab,aItens,5,.F.)
			if lMsErroAuto
				lSuccess := .F.
				MostraErro()
			else
				MsgInfo( "Pedido "+ cPedido +" excluído com sucesso!", 'S U C E S S O !' )
				Processa( {|| fPedPen( .F./*lNoInt*/, 2, aColPro[ oBrwPro:nAt ][ nPosPrd ] /*cProd*/ ) }, 'Aguarde!','Buscando pedidos não atendidos!' )
			endif
		endif

	endif
	cFilAnt := cFilHist

return lSuccess

/*/{Protheus.doc} fExcPed
Função para confirmar e excluir o pedido de compra posicionado na grid de "Pedidos em aberto".
A exclusão é sempre do pedido INTEIRO (todos os itens) - por isso pede confirmação explícita
antes de chamar orderDel(), e orienta o usuário a utilizar o botão Alterar (que pilota a tela
padrão A120Pedido) quando ele quiser excluir apenas UM item específico do pedido, não o pedido
todo.
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 07/08/2026
@param cFil, character, filial do pedido de compra (C7_FILIAL)
@param cPedido, character, número do pedido de compra (C7_NUM)
@return logical, lSuccess
/*/
static function fExcPed( cFil, cPedido )

	local lSuccess := .F. as logical

	if MsgYesNo( 'Tem certeza de que deseja excluir TODO o pedido '+ AllTrim( cPedido ) +'?'+ Chr(13)+Chr(10) +;
	             'Se quiser eliminar apenas UM dos itens do pedido, utilize o botão "Alterar" e exclua'+;
	             ' somente a linha desejada diretamente na tela do pedido.', 'A T E N Ç Ã O !' )
		lSuccess := orderDel( cFil, cPedido )
	endif

return lSuccess


/*/{Protheus.doc} pilotA120
Função para "pilotar" a rotina padrão A120Pedido (MATA120) diretamente, fora do fluxo padrão de
AxCadastro/mBrowse, para visualizar (nOpcX=2) ou alterar (nOpcX=4) um pedido de compra a partir
da tela de pedidos em aberto (fPedFor). A120Pedido não posiciona a SC7 internamente - espera que
já esteja posicionada no registro correto antes da chamada - e depende de variáveis Private que
normalmente são declaradas pela rotina padrão Mata120()/motor de execução do aRotina antes de
chegar até ela: aRotina, l120Auto, INCLUI e ALTERA são replicadas aqui (mesmo padrão já usado
nesta rotina para pilotar A120Mail em sndMail) para que a função padrão execute sem erros.
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 05/08/2026
@param cFil, character, filial do pedido de compra (C7_FILIAL)
@param cPedido, character, número do pedido de compra (C7_NUM)
@param nOpcX, numeric, 2=Visualizar ou 4=Alterar
/*/
static function pilotA120( cFil, cPedido, nOpcX )

	local cFilHist := cFilAnt

	// Replica o mesmo bloco de variáveis Private que Mata120() declara no início da rotina padrão
	// (antes de despachar para AxCadastro/A120Pedido), já que estamos pilotando A120Pedido direto
	// e pulando esse ponto de entrada - qualquer uma dessas pode ser lida por A120Pedido ou por
	// sub-rotinas chamadas a partir dela (ex: A120Forn) durante a visualização/alteração do pedido
	Private aBackSC7   := {}
	Private aAutoCab   := Nil
	Private aAutoItens := Nil
	Private aRatCTBPC  := {}
	Private aAdtPC     := {}
	Private aRatProj   := {}
	Private nAutoAdt   := 0 as numeric
	Private nTipoPed   := 1 // 1-Pedido de compra 2-Autorizacao Entrega
	Private cCadastro  := "Pedidos de Compra"
	Private l120Auto   := .F. as logical
	Private lPedido    := .T. as logical
	Private lGatilha   := .T. as logical
	Private lVldHead   := GetNewPar( "MV_VLDHEAD", .T. )
	Private aImpIB2    := {}
	Private aImpCCO    := {}
	Private aImpSFC    := {}
	Private aImpSFF    := {}
	Private aImpSFH    := {}
	Private aImpLivr   := {}
	Private aTesMXF    := {}
	Private lPerg      := .T. as logical
	Private aHeadAud   := {}
	Private aGravaAud  := {}
	Private cForAntAUT := "" as character
	Private cLojAntAUT := "" as character

	// Flags de modo do framework: normalmente vêm do motor de execução do aRotina/AxCadastro,
	// aqui precisam ser replicadas manualmente já que estamos chamando A120Pedido diretamente
	Private aRotina := {}
	Private INCLUI  := .F. as logical
	Private ALTERA  := ( nOpcX == 4 ) as logical

	aAdd( aRotina, { "Pesquisar" , "PesqBrw"   , 0, 1, 0, .F. } )
	aAdd( aRotina, { "Visualizar", "A120Pedido", 0, 2, 0, Nil } )
	aAdd( aRotina, { "Incluir"   , "A120Pedido", 0, 3, 0, Nil } )
	aAdd( aRotina, { "Alterar"   , "A120Pedido", 0, 4, 6, Nil } )
	aAdd( aRotina, { "Excluir"   , "A120Pedido", 0, 5, 7, Nil } )

	cFilAnt := cFil

	DBSelectArea( 'SC7' )
	SC7->( DBSetOrder( 1 ) )
	if SC7->( DBSeek( FWxFilial( 'SC7' ) + cPedido ) )
		A120Pedido( "SC7", SC7->( Recno() ), nOpcX, Nil, .F., .F., {}, .F. )
	endif

	cFilAnt := cFilHist

return Nil


/*/{Protheus.doc} sndMail
Função que envia e-mail para o fornecedor
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 11/14/2024
@param cPedido, character, ID do pedido
/*/
static function sndMail( cPedido )

	Private l120Auto  := .F. as logical
	Private aRotina   := {}  as array
	Private INCLUI    := .F. as logical
	Private ALTERA    := .F. as logical
	Private nTipoPed  := 1 // 1-Pedido de compra 2-Autorizacao Entrega
	Private cCadastro := "Pedidos de Compra"
	
	aAdd(aRotina,{"Pesquisar","PesqBrw"   , 0, 1, 0, .F. }) //"Pesquisar"
	aAdd(aRotina,{"Visualizar","A120Pedido", 0, 2, 0, Nil }) //"Visualizar"
	aAdd(aRotina,{"Incluir","A120Pedido", 0, 3, 0, Nil }) //"Incluir"
	aAdd(aRotina,{"ALterar","A120Pedido", 0, 4, 6, Nil }) //"Alterar"
	aAdd(aRotina,{"Excluir","A120Pedido", 0, 5, 7, Nil }) //"Excluir"
	aAdd(aRotina,{"Copia","A120Copia" , 0, 4, 0, Nil }) //"Copia"
	aAdd(aRotina,{"Reenvia e-mail","A120Mail"  , 0, 2, 0, Nil }) //"Reenvia e-mail"
	aAdd(aRotina,{"Imprimir","A120Impri" , 0, 2, 0, Nil }) //"Imprimir"
	aAdd(aRotina,{"Legenda","A120Legend", 0, 1, 0, .F. }) //"Legenda"
	aAdd(aRotina,{"Conhecimento","MsDocument", 0, 4, 0, Nil }) //"Conhecimento"}

	DBSelectArea( 'SC7' )
	SC7->( DBSetOrder( 1 ) )
	if DBSeek( FWxFilial( 'SC7' ) + cPedido )
		A120Mail("SC7", SC7->( Recno() ), 2 )
	endif
return Nil

/*/{Protheus.doc} colPos
Função para capturar a posição de um campo em objetos do tipo getDados
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 6/7/2022
@param oObj, object, objeto do tipo getDados
@param cField, character, nome da coluna a ser retornada
@return numeric, nPos
/*/
static function colPos( oObj, cField )
return aScan( oObj:aHeader, {|x| AllTrim( x[2] ) == cField } )

/*
+-----------------+-------------------------+---------------------------------+-------------------+
| Fonte: GMPAICOM | Funcao:  fPedPen        | Autor: Jean Carlos P. Saggin    |  Data: 01.08.2019 |
+-----------------+-------------------------+---------------------------------+-------------------+
| Descricao: Função para atualizar grid de pedidos pendentes referente ao produto                 |
+-------------------------------------------------------------------------------------------------+
| Parametros recebidos: lNoInt, nOpc, cProd                                                       |
| lNotInt - Indica se a função foi chamada sem interface criada .T.=Sem Interface ou .F.=Com Int. |
| nOpc - 1=Exibe pedidos pendentes do produto com o fornecedor ou 2=Exibe pedidos pendentes para  |
|        o produto                                                                                |
| cProd - Codigo do produto que está sendo analisado                                              |
+-------------------------------------------------------------------------------------------------+
| Retorno da funcao: Nil                                                                          |
+-------------------------------------------------------------------------------------------------+  
*/
Static Function fPedPen( lNoInt, nOpc, cProd, lTudo, cForn, cProdDes )
	
	Local cQuery := ""
	Default lNoInt  := .F.
	Default nOpc    := 2		// Exibe os pedidos pendentes para o produto
	Default lTudo   := .F.		// .T. = ignora cProd e traz todos os pedidos em aberto (filtro "Tudo")
	Default cForn   := ""		// Filtro opcional por nome do fornecedor (usado somente quando lTudo)
	Default cProdDes:= ""		// Filtro opcional por descrição do produto (usado somente quando lTudo)
	
	aColsEx := {}

	cQuery += "SELECT C7.C7_FILIAL, C7.C7_FILENT, C7.C7_NUM NUMERO, C7_ITEM, C7.C7_PRODUTO, B1.B1_DESC, C7_CONAPRO, SUM( C7.C7_QUANT ) C7_QUANT, SUM(C7.C7_QUANT - C7.C7_QUJE) SALDO, C7.C7_PRECO, SUM( C7.C7_TOTAL ) C7_TOTAL, " + CEOL
	cQuery += "       C7.C7_DATPRF, C7.C7_EMISSAO, C7.C7_FORNECE, C7.C7_LOJA, A2.A2_NOME, C7.C7_USER " + CEOL
	cQuery += "FROM "+ RetSqlName( 'SC7' ) +" C7 " + CEOL
	
	cQuery += "INNER JOIN "+ RetSqlName( 'SB1' ) +" B1 "+ CEOL
	cQuery += " ON B1.B1_FILIAL  "+ U_JSFILIAL( "SB1", _aFil ) +" "+ CEOL
	cQuery += "AND B1.B1_COD     = C7.C7_PRODUTO " + CEOL
	cQuery += "AND B1.D_E_L_E_T_ = ' ' " + CEOL
	
	cQuery += "INNER JOIN "+ RetSqlName( 'SA2' ) +" A2 " + CEOL
	cQuery += " ON A2.A2_FILIAL " + U_JSFILIAL( "SA2", _aFil ) +" "+ CEOL
	cQuery += "AND A2.A2_COD     = C7.C7_FORNECE " + CEOL
	cQuery += "AND A2.A2_LOJA    = C7.C7_LOJA "+ CEOL
	cQuery += "AND A2.D_E_L_E_T_ = ' ' " + CEOL
	
	cQuery += "WHERE C7.C7_FILIAL  "+ U_JSFILIAL( 'SC7', _aFil ) +" "+ CEOL
	if lTudo
		if ! Empty( AllTrim( cForn ) )
			cQuery += "  AND Upper( A2.A2_NOME ) LIKE '%"+ Upper( AllTrim( cForn ) ) +"%' " + CEOL
		endif
		if ! Empty( AllTrim( cProdDes ) )
			cQuery += "  AND Upper( B1.B1_DESC ) LIKE '%"+ Upper( AllTrim( cProdDes ) ) +"%' " + CEOL
		endif
	else
		cQuery += "  AND C7.C7_PRODUTO = '"+ cProd +"' " + CEOL
	endif
	cQuery += "  AND C7.C7_RESIDUO <> 'S' " + CEOL
	cQuery += "  AND C7.C7_ENCER   <> 'E' " + CEOL
	cQuery += "  AND C7.D_E_L_E_T_ = ' ' " + CEOL
	
	cQuery += "GROUP BY C7.C7_FILIAL, C7.C7_FILENT, C7.C7_NUM, C7.C7_ITEM, C7.C7_PRODUTO, B1.B1_DESC, C7_CONAPRO, C7.C7_PRECO, C7.C7_DATPRF, C7.C7_EMISSAO, C7.C7_FORNECE, C7.C7_LOJA, A2.A2_NOME, C7.C7_USER " + CEOL
	cQuery += "ORDER BY C7.C7_FILIAL, C7.C7_FILENT, C7.C7_DATPRF, C7.C7_NUM " + CEOL
	
	TcQuery cQuery New Alias 'PEDTMP'
	DbSelectArea( 'PEDTMP' )
	
	// Seta o tipo de conteúdo dos campos quando for data
    TcSetField( 'PEDTMP', 'C7_DATPRF' , 'D' )
	TcSetField( 'PEDTMP', 'C7_EMISSAO', 'D' )
	
	PEDTMP->( DbGoTop() )
	
	If !PEDTMP->( EOF() )
		While !PEDTMP->( EOF() )
			
			aAdd( aColsEx, { iif( PEDTMP->C7_CONAPRO == 'B', "BR_AZUL", "BR_VERDE" ),;
							 PEDTMP->C7_FILIAL,;
							 PEDTMP->C7_FILENT,;
			                 PEDTMP->NUMERO,;	
			                 PEDTMP->C7_ITEM,;
			                 PEDTMP->C7_PRODUTO,;
			                 PEDTMP->B1_DESC,;
			                 PEDTMP->C7_QUANT,;
			                 PEDTMP->SALDO,;
			                 PEDTMP->C7_PRECO,;
			                 PEDTMP->C7_TOTAL,;
							 PEDTMP->C7_EMISSAO,;
			                 PEDTMP->C7_DATPRF,;
			                 PEDTMP->C7_FORNECE,;
			                 PEDTMP->C7_LOJA,;
			                 PEDTMP->A2_NOME,;
			                 UsrRetName( PEDTMP->C7_USER ),;
			                 .F.} )
			
			PEDTMP->( DbSkip() )
			
		EndDo
	EndIf
	PEDTMP->( DbCloseArea() )
	
	if !lNoInt
		oGrid:aCols := aClone( aColsEx )
		oGrid:ForceRefresh()
		oDlgPed:Refresh()
	EndIf
	
Return ( Nil )

/*/{Protheus.doc} fLoadAna
Função para carregar a análise gráfica de sazonalidade por filial
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 12/16/2024
@param lNoInt, logical, indica se a execução está sendo feita sem interface
/*/
Static Function fLoadAna( lNoInt )
	
	Local aArea    := GetArea()
	Local cQuery   := ""
	Local aPer     := {}
	Local dIni     := Nil
	Local dFim     := Nil
	Local aMes     :={'jan', 'fev', 'mar', 'abr', 'mai', 'jun', 'jul', 'ago', 'set', 'out', 'nov', 'dez'}
	Local nX       := 0
	Local aTemp    := {}
	local aCliLoja := {} as array
	Local cINCli   := "" as character
	local nAux     := 0  as numeric
	local nVendido := 0  as numeric
	local nProduz  := 0  as numeric
	local lPEPNC08 := ExistBlock( 'PEPNC08' )
	local cFilExcl := "" as character
	local aFilChk  := {} as array
	local nCM12M   := 0 as numeric
	local nCM06M   := 0 as numeric
	local nCM03M   := 0 as numeric
	local nCMAnt   := 0 as numeric
	local aFilMis  := {} as array
	local aSnpMed  := {} as array
	// local oData    := JsonObject():New()
	// local aData    := {}

	Default lNoInt := .F.

	oDash:DeActivate()
	// aAdd( aData, { 'Período', 'Quantidade' } )

	// Tipo de período "Misto": 5 barras fixas (12m/6m/3m/mês anterior pré-calculados + mês atual em tempo real) - item 21a
	if cCboAna == '4'

		oLblAna:CCAPTION := ''

		if oBrwPro != Nil .and. Len( aColPro ) > 0

			oDash:SetPicture( "@E 999,999,999.9" )	// 1 casa decimal - exclusivo do tipo "Misto", para o rotulo da barra bater com a proporcao exibida
			// Resolve a(s) filial(is) a consolidar conforme a seleção do combo oCboFil (mesma
			// interpretação de XX/YY já usada mais abaixo nesta função para os demais tipos de
			// período): XX=Todas as filiais da empresa, YY=Filtro de filiais (_aFil) ou uma
			// filial específica selecionada no combo
			aFilMis := {}
			if cCboFil == 'XX'
				aEval( getCboFil(), {|x| iif( Left(x,2) != 'XX' .and. Left(x,2) != 'YY', aAdd( aFilMis, SubStr( x, 1, At('=',x)-1 ) ), Nil ) } )
			elseif cCboFil == 'YY'
				aFilMis := aClone( _aFil )
			else
				aFilMis := { cCboFil }
			endif

			// Consolida (soma) os índices pré-calculados das filiais selecionadas via getSnpMed - mesma
			// função usada pela tela "Quantidades x Filial" (PCOMPRE), garantindo que os números sempre
			// batem entre as duas telas; getSnpMed já resolve o DTREF mais recente de cada filial
			// individualmente, então filiais cujo GMINDPRO rodou em dias diferentes não ficam de fora
			nCM12M := 0
			nCM06M := 0
			nCM03M := 0
			nCMAnt := 0
			aEval( aFilMis, {|cFilMis| aSnpMed := getSnpMed( cFilMis, aColPro[oBrwPro:nAt][nPosPrd] ),;
			                           nCM12M += aSnpMed[1],;
			                           nCM06M += aSnpMed[2],;
			                           nCM03M += aSnpMed[3],;
			                           nCMAnt += aSnpMed[4] } )

			oDash:AddSerie( '12 Meses'  , nCM12M )
			oDash:AddSerie( '6 Meses'   , nCM06M )
			oDash:AddSerie( '3 Meses'   , nCM03M )
			oDash:AddSerie( 'Mês Ant.'  , nCMAnt )
			oDash:AddSerie( 'Mês Atual' , getMedia( aFilMis, aColPro[ oBrwPro:nAt ][ nPosPrd ], 1 ) )	// Calculado em tempo real (mês em andamento), consolidado nas mesmas filiais

		endif

		oDash:Activate()
		RestArea( aArea )
		Return ( Nil )

	endif

	aCliLoja := U_JSCLISM0()
	if len( aCliLoja ) > 0
        aEval( aCliLoja, {|x| nAux++, cINCli += "'"+ x[1] + x[2] +"'" + iif( nAux < len(aCliLoja), ',', '' ) } )
    endif

	// Monta lista de filiais dentro do escopo selecionado que ainda devem ignorar movimentações intra-grupo (TRFFIL <> 'S')
	if cCboFil == 'XX'
		aEval( getCboFil(), {|x| iif( Left(x,2) != 'XX' .and. Left(x,2) != 'YY', aAdd( aFilChk, SubStr( x, 1, At('=',x)-1 ) ), Nil ) } )
	elseif cCboFil == 'YY'
		aFilChk := aClone( _aFil )
	else
		aFilChk := { cCboFil }
	endif
	aEval( aFilChk, {|x| iif( ! U_JSTRFFIL( x ), ( cFilExcl += iif( !Empty(cFilExcl), ',', '' ) +"'"+ x +"'" ), Nil ) } )

	If cCboAna == '3'		// Mensal 
		oLblAna:CCAPTION := iif( nGetQtd == 0, '...', iif( nGetQtd > 1, 'meses', 'mês' ) )
	ElseIf cCboAna == '2'	// Semanal
		oLblAna:CCAPTION := iif( nGetQtd == 0, '...', iif( nGetQtd > 1, 'semanas', 'semana' ) )
	Else
		oLblAna:CCAPTION := iif( nGetQtd == 0, '...', iif( nGetQtd > 1, 'dias', 'dia' ) )
	EndIf
	
	// Monta os períodos para serem analisados
	if nGetQtd > 0
		For nX := 1 to nGetQtd
			
			if cCboAna == '3'		// Mensal
				if nX == 1
					dIni := Date() - ( Day( Date() ) -1 )
					dFim := Date()
				Else
					dFim := dIni-1
					dIni := dFim - ( Day( dFim ) -1 ) 
				EndIf
				aAdd( aPer, { dIni, dFim, aMes[Month( dIni )]+'/'+SubStr( StrZero(Year(dIni),4),03,02) } )
			ElseIf cCboAna == '2'	// Semanal
				if nX == 1
					dIni := Date() - (Dow( Date() )-1)
					dFim := Date()
				Else
					dFim := dIni-1
					dIni := dFim - (Dow( dFim )-1)
				EndIf
				aAdd( aPer, { dIni, dFim, cValToChar( Day(dIni) )+'/'+cValToChar( Month(dIni)) +' à '+ cValToChar( Day(dFim) )+'/'+cValToChar( Month(dFim)) } )
			Elseif cCboAna == '1'	// Diário
				dIni := iif( nX==1, Date(), dIni-1 ) 
				dFim := dIni
				aAdd( aPer, { dIni, dFim, DtoC( dIni ) } )
			EndIf
			
		Next nX
	EndIf
	
	aSort( aPer,,,{ |x, y| x[1] < y[1] } )
	
	// Antes de processar os dados para o gráfico, verifica se existe conteúdo no grid de produtos
	if oBrwPro != Nil .and. Len( aColPro ) > 0

		aTemp   := StrTokArr( AllTrim( aColPro[ oBrwPro:nAt ][ nPosDes ] ), ' ' )
		cDesPro := ""
		aEval( aTemp, { |x| cDesPro += SubStr( x, 01, iif( Len( x ) >= 3, 3, Len( x ) ) ) +' ' } )
		
		// Monta comando para leitura dos dados do banco
		cQuery := ""
		oDash:SetPicture( "@E 999,999,999" )
		For nX := 1 to Len( aPer )
			
			// Query para identificar saídas referente ao produto
			cQuery := "SELECT ROUND(COALESCE(SUM(D2.D2_QUANT),0),0) QTDVEN FROM "+ RetSqlName( 'SD2' ) +" D2 " + CEOL
			cQuery += "WHERE 0=0 "+ CEOL
			
			if cCboFil != 'XX'		// Todas as filiais
				if cCboFil == 'YY'	// Filtro de filiais
					cQuery += "  AND D2.D2_FILIAL "+ U_JSFILIAL( 'SD2', _aFil ) +" "+ CEOL
				else
					cQuery += "  AND D2.D2_FILIAL = '"+ cCboFil +"' " + CEOL
				endif
			endif
			cQuery += "  AND D2.D2_COD     = '"+ aColPro[ oBrwPro:nAt ][ nPosPrd ] +"' " + CEOL
			cQuery += "  AND D2.D2_TIPO    = 'N' " + CEOL		// Apenas notas de saída do tipo N
			cQuery += "  AND D2.D2_EMISSAO BETWEEN '"+ DtoS( aPer[nX][01] ) +"' AND '"+ DtoS( aPer[nX][02] ) +"' " + CEOL
			if ! Empty( cINCli ) .and. ! Empty( cFilExcl )			// Codigos de clientes referente as filiais do cadastro de empresas, restrito as filiais que nao consideram transferencia intra-grupo
				cQuery += "  AND ( CONCAT(D2.D2_CLIENTE,D2.D2_LOJA) NOT IN ( "+ cINCli +" ) OR D2.D2_FILIAL NOT IN ( "+ cFilExcl +" ) ) " + CEOL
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
				// Parâmetro 2: Indica a query padrão do sistema
				// Retorno esperado: query completa modificada ou incrementada pronta para execução
				xPEPNC08 := ExecBlock( 'PEPNC08', .F., .F., { 3, cQuery } )
				if ValType( xPEPNC08 ) == 'C' .and. ! Empty( xPEPNC08 )
					cQuery := xPEPNC08
				endif
			endif

			DBUseArea( .T., "TOPCONN", TcGenQry(,,cQuery), "TMPVEN" /* cAlias */, .F. /* lShared */, .T. /* lReadOnly */ )
			nVendido := 0
			If !TMPVEN->( EOF() )
				nVendido := TMPVEN->QTDVEN
			EndIf
			TMPVEN->( DbCloseArea() )

			cQuery := "SELECT COALESCE(SUM(D3.D3_QUANT),0) AS QTDPROD FROM "+ RetSqlName( 'SD3' ) +" D3 " + CEOL
			cQuery += "WHERE 0=0 " + CEOL
			if cCboFil != 'XX'		// Todas as filiais
				if cCboFil == 'YY'	// Filtro de filiais
					cQuery += "  AND D3.D3_FILIAL "+ U_JSFILIAL( "SD3", _aFil ) +" " + CEOL
				else
					cQuery += "  AND D3.D3_FILIAL = '"+ cCboFil +"' " + CEOL
				endif
			endif
			
			cQuery += "  AND D3.D3_COD    = '"+ aColPro[ oBrwPro:nAt ][ nPosPrd ] +"' " + CEOL
			cQuery += "  AND D3.D3_EMISSAO BETWEEN '"+ DtoS( aPer[nX][01] ) +"' AND '"+ DtoS( aPer[nX][02] ) +"' " + CEOL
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
				// Parâmetro 2: Indica a query padrão do sistema
				// Retorno esperado: query completa modificada ou incrementada pronta para execução
				xPEPNC08 := ExecBlock( 'PEPNC08', .F., .F., { 4, cQuery } )
				if ValType( xPEPNC08 ) == 'C' .and. ! Empty( xPEPNC08 )
					cQuery := xPEPNC08
				endif
			endif
		
			DBUseArea( .T., "TOPCONN", TcGenQry(,,cQuery), "TMPVEN" /* cAlias */, .F. /* lShared */, .T. /* lReadOnly */ )
			nProduz := 0
			If !TMPVEN->( EOF() )
				nProduz := TMPVEN->QTDPROD
			EndIf
			TMPVEN->( DbCloseArea() )
			
			// aAdd( aData, { aPer[nX][03],; 
			// 			   nVendido + nProduz } )
			oDash:AddSerie( aPer[nX][03], nVendido + nProduz )

		Next nX
		
	EndIf

	// Atualiza visualização do gráfico conforme dados
	// oData:Set( aData )
	// oChart:SetData( oData )
	// oWebEngine:Navigate( oChart:loadHTML( '2' ) )
	oDash:Activate()
	
	RestArea( aArea )
Return ( Nil )

/*/{Protheus.doc} fLoadInf
Função para recálculo dos dados do grid de compras com base nos parâmetros estipulados pelo comprador
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@param aMPs, array, vetor de MPs para cálculo das informações de compras quando produto analisado for tipo PA
@since 7/9/2019
/*/
Static Function fLoadInf( aMPs, lAll, lEnd )
	
	Local cQuery    := ""
	Local nQtd      := 0
	Local nAtual    := 0
	Local nX        := 0
	Local nIndGir   := 0
	Local nPrjEst   := 0 // Armazena projeção do cálculo de duração do estoque atual do produto
	Local nQtdCom   := 0 // Armazena o resultado do cálculo da quantidade a ser comprada
	Local aInfPrd   := {}
	Local aAux      := {}
	Local nDurPrv   := 0
	local nLeadTime := 0  as numeric
	local cLeadTime := "" as character
	local nPrice    := 0  as numeric
	local cFornece  := "" as character
	local cLoja     := "" as character
	local cCodPrF   := "" as character	// A5_CODPRF do fornecedor atualmente resolvido para o produto
	local nQtdAtual := 0  as numeric
	local cProdAnt  := "" as character
	local cProdFor  := "" as character	// Produto para o qual cFornece/cLoja ja foram calculados (garante 1 fornecedor por produto, nao por filial)
	local aGrpOk    := {} as array	// Produtos ja processados por fGrpCalNec neste carregamento (evita recalcular por filial)
	local nEstoque  := 0  as numeric
	local lPEPNC04  := ExistBlock( 'PEPNC04' )
	local aLinPro   := {} as array
	local nLinPro   := 0 as numeric
	local cTabPrc   := "" as character
	local cPrdPrc   := "" as character
	local cPEPNC06  := "" as character
	local lPEPNC06  := ExistBlock( 'PEPNC06' )
	local aBkpPro   := {} as array
	local aBkpFull  := {}
	local aBkpFil   := {}
	local aReturn   := {} as array
	local lPA       := .F. as logical
	local cWhereIA  := "" as character	// Filtro por IA (MV_X_PNC21) aplicado na leitura dos produtos
	local bErroAnt  as codeblock
	local cErroSQL  := "" as character
	local aFilVaz   := {} as array
	local aRotQry   := {} as array	// Filtro por rótulos (aFilRot) aplicado na leitura dos produtos
	local cEntTit   := "" as character		// Indicação da entrega centralizada (MV_X_PNC23) no título da janela de produtos
	local hOriCon   := Nil					// Origens do estoque mínimo/máximo já somadas por produto na consolidação das filiais
	local cOriMM    := "" as character		// Produto + origem do estoque mínimo/máximo da filial (mmOrigem)
	local lOriSom   := .F. as logical
	
	default aMPs := {} 
	default lAll := .T. 
	default lEnd := .F.
	
	// Posiciona no índice da tabela de produtos a serem fabricados
	DBSelectArea( 'TMPSC2' )
	TMPSC2->( DBSetOrder( 1 ) )

	// Zera variáveis apenas quando estiver na função principal
	if len( aMPs ) > 0
		aBkpPro  := aClone( aColPro )
		aBkpFull := aClone( aFullPro )
		aBkpFil  := aClone( _aProdFil )
	endif
	aColPro   := {}
	aFullPro  := {}
	_aProdFil := {}

	// Fornecedores que sejam empresas do mesmo grupo econômico (usado por betterSupplier/qryAvgLt
	// para desconsiderá-los como fornecedor válido) - calculado uma única vez, fora do while abaixo
	Private cFornSM0 := montaSM0()

	// Processa os dados de análise apena quando o usuário selecionou alguma filial
	if len( _aFil ) > 0
			
		// Filtro por IA (MV_X_PNC21) só se aplica à análise principal, não à consulta de MPs específicas, e só com o
		// recurso ligado: com o parâmetro desligado, qualquer expressão remanescente (ex.: processo restaurado) é ignorada
		if len( aMPs ) == 0 .and. Type( 'cAIWhere' ) == 'C' .and. iaAtiva()
			cWhereIA := cAIWhere
		endif

		// Filtro por rótulos dos produtos: só na análise principal (não na consulta de MPs específicas)
		if len( aMPs ) == 0 .and. Type( 'aFilRot' ) == 'A'
			aRotQry := aFilRot
		endif

		// Consulta todos os produtos para exibí-los no grid
		cQuery := U_JSQRYINF( aConfig, _aFilters, _cPedSol, aPEPNC05, aMPs, cWhereIA, aRotQry )	
		
		// CopyToClipBoard( cQuery )
		// MsgInfo( 'Query copiada!', 'SQL' )

		if Empty( cWhereIA )
			DBUseArea( .T., "TOPCONN", TcGenQry(,,cQuery), "PRDTMP", .F., .T. )
		else
			// A expressão da IA já foi validada (U_JSAIVLD), mas ainda pode conter erro de sintaxe para o banco em
			// uso: captura a falha, avisa o usuário e segue com o resultado vazio, sem derrubar a tela
			bErroAnt := ErrorBlock( {|oErr| cErroSQL := oErr:Description, Break( oErr ) } )
			BEGIN SEQUENCE
				DBUseArea( .T., "TOPCONN", TcGenQry(,,cQuery), "PRDTMP", .F., .T. )
			END SEQUENCE
			ErrorBlock( bErroAnt )
			if Select( 'PRDTMP' ) == 0
				hlp( 'FILTRO_IA',;
					 'O filtro gerado pela IA não pôde ser executado no banco de dados: '+ AllTrim( cErroSQL ) +' '+ AllTrim( TCSQLError() ),;
					 'Ajuste a descrição do filtro (botão Filtro) e tente novamente.' )
				cAIWhere := ""
				aFilVaz  := aClone( _aFilters )
				aFilVaz[len(aFilVaz)] := .T.		// lCancel: mesma estrutura de colunas, sem registros
				cQuery   := U_JSQRYINF( aConfig, aFilVaz, _cPedSol, aPEPNC05, aMPs )
				DBUseArea( .T., "TOPCONN", TcGenQry(,,cQuery), "PRDTMP", .F., .T. )
			endif
		endif
		Count to nQtd
		
		// Define o tamanho da régua para seguir com o processamento
		ProcRegua( nQtd )
		
		PRDTMP->( DbGoTop() )
		if !PRDTMP->( EOF() )
			
			DbSelectArea( 'SB1' )
			DBSelectArea( 'FORTMP' )
			DBSelectArea( 'SA2' )
			SA2->( DBSetOrder( 1 ) )
			FORTMP->( DBSetOrder( 2 ) )		// COD + LOJA

			While !PRDTMP->( EOF() )

				// Se usuário cancelou a execução, interrompe o processamento
				if lEnd
					Exit
				endif

				nAtual++
				IncProc( 'Analisando '+ AllTrim( SubStr( PRDTMP->B1_DESC, 01, 30 ) ) + '('+ AllTrim( cValToChar( nAtual ) ) +'/'+ AllTrim( cValToChar( nQtd ) ) +')' )
				
				lPA := U_JSISPA( PRDTMP->B1_COD )

				// Calcula o melhor fornecedor uma unica vez por produto (nao por produto+filial): garante
				// um fornecedor unico para o produto em todas as filiais selecionadas, evitando que a
				// consolidacao entre filiais (mais abaixo) e o carrinho de compras (aCarFil/fCarCom/fGrvPed,
				// que assumem 1 fornecedor por produto) fiquem inconsistentes quando o "melhor fornecedor"
				// calculado isoladamente varia de uma filial para outra do mesmo produto.
				if PRDTMP->B1_COD != cProdFor
					if ! lPA
						aAux := {}
						aAux := betterSupplier( PRDTMP->B1_COD,;
												aConfig,;
												iif( len( aMPs ) == 0, _aFilters[03], Space(TAMSX3('A2_COD')[1]) ),;
												iif( len( aMPs ) == 0, _aFilters[06], Space(TAMSX3('A2_LOJA')[1]) ) )
						cFornece := PADR( aAux[1], TAMSX3('A2_COD')[1], ' ' )		// Codigo do fornecedor
						cLoja    := PADR( aAux[2], TAMSX3('A2_LOJA')[1], ' ' )		// Codigo da loja
					else
						cFornece := Space( TAMSX3('A2_COD')[1] )
						cLoja    := Space( TAMSX3('A2_LOJA')[1] )
					endif
					cProdFor := PRDTMP->B1_COD

					// Codigo do produto no fornecedor (A5_CODPRF) - busca exata pelo vinculo SA5 do fornecedor
					// recem-resolvido acima; fica em branco se nao existir vinculo SA5 para esse fornecedor+loja
					if ! Empty( cFornece ) .and. ! Empty( cLoja )
						cCodPrF := RetField( 'SA5', 1, FWxFilial('SA5') + cFornece + cLoja + PRDTMP->B1_COD, 'A5_CODPRF' )
					else
						cCodPrF := ""
					endif
				endif

				// Identifica lead-time conforme regra definida para produto, fornecedor (informado) ou fornecedor (calculado)
				if PRDTMP->B1_PE > 0
					nLeadTime := PRDTMP->B1_PE
					cLeadTime := 'P'		// Produto
				elseif lPA
					nLeadTime := calcLt( PRDTMP->B1_COD )
					cLeadTime := 'C'
				else 
					// Posiciona no fornecedor e loja
					if SA2->( DBSeek( FWxFilial( 'SA2' ) + cFornece + cLoja ) )
						if SA2->A2_X_LTIME > 0
							nLeadTime := SA2->A2_X_LTIME
							cLeadTime := 'F'		// Fornecedor
						else
							nLeadTime := calcLt( PRDTMP->B1_COD, cFornece, cLoja )
							cLeadTime := 'C'		// Calculado					
						endif
					endif
				endif 
				
				// PE para manipulação do saldo em estoque
				if lPEPNC04
					nEstoque  := ExecBlock( "PEPNC04", .F., .F., { aConfig, PRDTMP->B1_COD, PRDTMP->ESTOQUE } )
				else
					nEstoque := PRDTMP->ESTOQUE
				endif

				// Cálculo da duração do estoque com os pedidos de compra aprovados
				nQtdAtual := iif( aConfig[24] == 'S', nEstoque - PRDTMP->EMPENHO, nEstoque )
				nPrjEst   := Round( ( nQtdAtual - PRDTMP->B1_EMIN + PRDTMP->QTDCOMP )/ PRDTMP->(FieldGet( FieldPos( 'CONMED' ) )), 0 )
				if nPrjEst > 999   
					nPrjEst := 999
				elseif nPrjEst < 0
					nPrjEst := 0
				EndIf
				
				// Cálculo da duração prevista quando as quantidades bloqueadas forem liberadas
				nDurPrv := Round( ( nQtdAtual + PRDTMP->QTDCOMP + PRDTMP->QTDBLOQ )/ PRDTMP->( FieldGet( FieldPos( 'CONMED' ) ) ), 0 ) - nLeadTime
				if nDurPrv > 999 
					nDurPrv := 999
				elseif nDurPrv < 0
					nDurPrv := 0
				EndIf
				
				aInfPrd := { nSpinBx /*nDias*/,;
							nLeadTime /*nLdTime*/,;
							nPrjEst,;
							PRDTMP->( FieldGet( FieldPos( 'CONMED' ) ) ) /*nConMed*/,;
							PRDTMP->B1_LM /*nLotMin*/,;
							PRDTMP->B1_QE /*nQtdEmb*/,;
							PRDTMP->B1_LE /* nLotEco */,;
							PRDTMP->B1_EMIN /* nEstSeg */,;
							nEstoque /* nQtdEst */,; 
							PRDTMP->EMPENHO /* nQtdEmp */,;
							PRDTMP->QTDCOMP /* nQtdPed */,;
							PRDTMP->QTDSOL /*nQtdSol*/ ,;
							PRDTMP->ORDPROD /* nQtdPrd */ }

				// lSkipLot=.T.: guarda a necessidade bruta (ja zerada-se-negativa), sem ajuste de lote -
				// o ajuste de lote passa a ser aplicado uma unica vez por produto em fGrpCalNec()
				nQtdCom := fCalNec( aInfPrd, cPerfil, .T. /*lSkipLot*/ )

				// Trata produtos pelo índice de incidência
				nIndGir := PRDTMP->( FieldGet( FieldPos( 'INDINC' ) ) ) 
				nPrice  := priceSupplier( PRDTMP->B1_COD, cFornece, cLoja )
				cTabPrc := PADR(SuperGetMV( 'MV_TABPAD',,Space(TAMSX3('DA1_CODTAB')[1]) ), TAMSX3('DA0_CODTAB')[1], ' ')
				cPrdPrc := PRDTMP->B1_COD
				if lPEPNC06
					cPEPNC06 := ExecBlock( "PEPNC06", .F., .F., cPrdPrc )
					if valType( cPEPNC06 ) == 'C' .and. ! Empty( cPEPNC06 )
						cPrdPrc := cPEPNC06
					endif
				endif
				// Antes de adicionar o produto ao vetor, verifica se o mesmo já não está listado para esta filial
				if len( _aProdFil ) == 0 .or. aScan( _aProdFil, {|x| x[nPosPrd] == PRDTMP->B1_COD .and. x[len(x)] == PRDTMP->FILIAL } ) == 0
					
					aLinPro := Array(len(aHeaPro)+3)
					aLinPro[nPosInc] := nIndGir
					aLinPro[nPosChk] := aScan( aCarCom, {|x| x[carPos('C7_PRODUTO')] == PRDTMP->B1_COD } ) > 0 .or.;
										TMPSC2->( DBSeek( PRDTMP->B1_COD ) )
					aLinPro[nPosPrd] := PRDTMP->B1_COD
					aLinPro[nPosTip] := PRDTMP->B1_TIPO
					aLinPro[nPosDes] := PRDTMP->B1_DESC
					aLinPro[nPosUnM] := PRDTMP->B1_UM
					if PRDTMP->( FieldPos( 'ISCOMP' ) ) > 0 .and. PRDTMP->ISCOMP == 'S' .and. PRDTMP->NECREV >= 0
						// Componente com análise reversa habilitada: utiliza a sugestão materializada pelo job (U_JSREVEST)
						aLinPro[nPosNec] := PRDTMP->NECREV
						aLinPro[nPosOri] := 'E'		// E=Estrutura (análise reversa)
					else
						aLinPro[nPosNec] := nQtdCom
						aLinPro[nPosOri] := 'C'		// C=Consumo (cálculo convencional)
					endif
					aLinPro[nPosBlq] := PRDTMP->QTDBLOQ
					aLinPro[nPosNeg] := nPrice
					aLinPro[nPosUlt] := nPrice
					aLinPro[nPosPVe] := RetField( 'DA1', 1, FWxFilial( 'DA1' ) + cTabPrc + cPrdPrc, 'DA1_PRCVEN' )
					aLinPro[nPosCon] := PRDTMP->( FieldGet( FieldPos( 'CONMED' ) ) )
					aLinPro[nPosDur] := nPrjEst
					aLinPro[nPosDuP] := nDurPrv
					aLinPro[nPosEmE] := nEstoque
					aLinPro[nPosVen] := PRDTMP->EMPENHO
					aLinPro[nPosQtd] := PRDTMP->QTDCOMP
					aLinPro[nPosLdT] := nLeadTime
					aLinPro[nPosTLT] := cLeadTime
					aLinPro[nPosPrv] := StoD( PRDTMP->PRVENT )
					aLinPro[nPosUEn] := StoD( "" )			// Data da última entrada: preenchida em lote por ultEntPrd, após a leitura
					aLinPro[nPosQUE] := 0					// Quantidade da última entrada: idem
					aLinPro[nPosLtM] := PRDTMP->B1_LM
					aLinPro[nPosQtE] := PRDTMP->B1_QE
					aLinPro[nPosLtE] := PRDTMP->B1_LE
					aLinPro[nPosEMi] := PRDTMP->B1_EMIN
					aLinPro[nPosEMx] := PRDTMP->B1_EMAX
					aLinPro[nPosFor] := cFornece
					aLinPro[nPosLoj] := cLoja
					aLinPro[nPosCPF] := cCodPrF
					aLinPro[nPosSol] := PRDTMP->QTDSOL
					aLinPro[nPosOrd] := PRDTMP->ORDPROD
					if len( aPEPNC05 ) > 0
						aEval( aPEPNC05, {|x| aLinPro[gtMain(x)] := PRDTMP->( FieldGet( FieldPos( x ) ) ) } )
					endif
					aLinPro[len(aLinPro)] := PRDTMP->FILIAL
					aAdd( _aProdFil, aClone( aLinPro ) )
					aLinPro := {}

				endif
				
				PRDTMP->( DbSkip() )
			EndDo
		EndIf
		
		PRDTMP->( DbCloseArea() )

		// Data e quantidade da última entrada de compra de cada produto/filial: consulta separada da query principal, em lote
		ultEntPrd( _aProdFil )

		// Origem do estoque mínimo/máximo de cada filial (indicador ou cadastro do produto): a consolidação das filiais
		// (coluna da grid e modo Pool) soma cada registro uma única vez - o cadastro compartilhado não é multiplicado
		hOriMM := Nil
		if len( _aFil ) > 1
			mmMapOri()
		endif

		// Calcula a necessidade de compra consolidada de cada produto entre as filiais selecionadas
		// (modo Individual ou Pool, conforme aConfig[33]/MODNEC) - uma unica vez por produto, antes
		// do laco de consolidacao abaixo, que ja espera _aProdFil[...][nPosNec] com o valor final
		for nX := 1 to len( _aProdFil )
			if aScan( aGrpOk, _aProdFil[nX][nPosPrd] ) == 0 .and. _aProdFil[nX][nPosOri] != 'E'
				aAdd( aGrpOk, _aProdFil[nX][nPosPrd] )
				fGrpCalNec( _aProdFil[nX][nPosPrd] )
			endif
		next nX

		aLinPro := {}
		hOriCon := HMNew()
		for nX := 1 to len( _aProdFil )
			
			if ! _aProdFil[nX][nPosPrd] == cProdAnt
				nIndGir := 0
			endif

			// Define a importância do produto conforme a unidade em que o mesmo tem um melhor índice de giro
			nIndGir  := Max(_aProdFil[nX][1], nIndGir )
			cProdAnt := _aProdFil[nX][nPosPrd]

			if aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } ) == 0
				aAdd( aLinPro, nIndGir )
				for nLinPro := 2 to len(_aProdFil[nX])-1
					aAdd( aLinPro, _aProdFil[nX][nLinPro] )
				next nLinPro
				aAdd( aColPro, aClone( aLinPro ) )
				aLinPro := {}
				// Origem do estoque mínimo/máximo da primeira filial do produto, já contida na linha consolidada
				if len( _aFil ) > 1
					HMSet( hOriCon, AllTrim( _aProdFil[nX][nPosPrd] ) +'|'+ mmOrigem( _aProdFil[nX][nPosPrd], _aProdFil[nX][len(_aProdFil[nX])] ), .T. )
				endif

			else
				
				aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosInc] := nIndGir
				aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosNec] += _aProdFil[nX][nPosNec]		// Necessidade de Compra
				// Consolida a origem do cálculo entre as filiais (E=Estrutura, C=Consumo, P=Parcial)
				if ! aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosOri] == _aProdFil[nX][nPosOri]
					aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosOri] := 'P'
				endif
				aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosBlq] += _aProdFil[nX][nPosBlq]		// Ped. Compra Bloq.
				aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosQtd] += _aProdFil[nX][nPosQtd]		// Quantidade Comprada
				aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosSol] += _aProdFil[nX][nPosSol]		// Quantidade Solicitada
				aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosOrd] += _aProdFil[nX][nPosOrd]       // Quantidade Em Produção (OPs)
				aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosEmE] += _aProdFil[nX][nPosEmE]		// Quantidade de estoque atual
				aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosCon] += _aProdFil[nX][nPosCon]		// Consumo médio
				// Estoque mínimo/máximo: soma cada registro de origem uma única vez - o indicador (SBZ) de cada filial entra na
				// soma; o cadastro do produto (SB1) compartilhado pelas filiais sem indicador conta uma vez só
				if len( _aFil ) > 1
					cOriMM := AllTrim( _aProdFil[nX][nPosPrd] ) +'|'+ mmOrigem( _aProdFil[nX][nPosPrd], _aProdFil[nX][len(_aProdFil[nX])] )
					if ! HMGet( hOriCon, cOriMM, @lOriSom )
						HMSet( hOriCon, cOriMM, .T. )
						aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosEMi] += _aProdFil[nX][nPosEMi]		// Estoque mínimo
						aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosEMx] += _aProdFil[nX][nPosEMx]		// Estoque máximo
					endif
				else
					aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosEMi] += _aProdFil[nX][nPosEMi]		// Estoque mínimo
					aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosEMx] += _aProdFil[nX][nPosEMx]		// Estoque máximo
				endif
				// Última entrada de compra: a mais recente entre as filiais. A quantidade acompanha a data e, quando
				// mais de uma filial teve a última entrada na mesma data, as quantidades são somadas
				if nPosUEn > 2 .and. ! Empty( _aProdFil[nX][nPosUEn] )
					if _aProdFil[nX][nPosUEn] > aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosUEn]
						aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosUEn] := _aProdFil[nX][nPosUEn]
						if nPosQUE > 2
							aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosQUE] := _aProdFil[nX][nPosQUE]
						endif
					elseif nPosQUE > 2 .and. _aProdFil[nX][nPosUEn] == aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosUEn]
						aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosQUE] += _aProdFil[nX][nPosQUE]
					endif
				endif

				// Cálculo da duração do estoque com os pedidos de compra aprovados
				nPrjEst   := Round( ( aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosEmE] -; 
										aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosEMi] +; 
										aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosQtd] +;
										aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosOrd] ) /; 
										aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosCon], 0 )
				if nPrjEst > 999   
					nPrjEst := 999
				elseif nPrjEst < 0
					nPrjEst := 0
				EndIf

				aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosDur] := nPrjEst					// Duração do estoque e da qtde comprada

				// Cálculo da duração prevista quando as quantidades bloqueadas forem liberadas
				nDurPrv := Round( ( aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosEmE] -;
									aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosEMi] +; 
									aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosQtd] +; 
									aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosBlq] +;
									aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosOrd] )/; 
									aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosCon], 0 ) - _aProdFil[nX][nPosLdT]
				if nDurPrv > 999 
					nDurPrv := 999
				elseif nDurPrv < 0
					nDurPrv := 0
				EndIf

				aColPro[aScan( aColPro, {|x| x[nPosPrd] == _aProdFil[nX][nPosPrd] } )][nPosDuP] := nDurPrv					// Duração prevista (tira leadtime e soma quantidade bloqueada)

			endif

		next nX
	
	endif

	// Ordena o array pela descrição dos produtos que estão sendo exibidos
	aSort( aColPro,,,{|x,y| x[nPosDes] < y[nPosDes] } )

	// Rótulos vinculados aos produtos (colunas de status da grid principal)
	if len( aMPs ) == 0
		rotLoad()
	endif

	if len( aMPs ) > 0
		if ! lAll
			aEval( aColPro, {|x| iif( x[nPosNec] > 0, aAdd( aReturn, aClone(x) ), Nil ) } )
		else
			aReturn := aClone( aColPro )
		endif
		aColPro   := aClone( aBkpPro )
		aFullPro  := aClone( aBkpFull )
		_aProdFil := aClone( aBkpFil )
	else
		aFullPro := aClone( aColPro )
		aColPro  := chgFilter()
		aReturn  := aClone( aColPro )
		oBrwPro:SetArray(aColPro) 
		oBrwPro:UpdateBrowse()
		// Apenas atualiza o browse de fornecedores quando a alteração não partir dele mesmo
		if !isInCallStack( 'A2LTMCHG' )
			oBrwFor:Refresh(.T. /* lGoTop */)
			oBrwFor:UpdateBrowse()
		endif
		fLoadAna()

		// Atualiza o título da janela de produtos com a data/hora dos últimos cálculos (convencional e reverso) a cada refresh da tela principal
		cLastRun := AllTrim( SuperGetMv( 'MV_X_PNC12',,"" ) )
		cLastRev := U_JSLASTREV( cFilAnt )
		// Indica no título quando a compra multi-filial está com a entrega centralizada na filial corrente (MV_X_PNC23)
		cEntTit := ""
		if entCent()
			cEntTit := ' | Entrega centralizada na filial '+ AllTrim( cFilAnt )
		endif
		if ValType( oLayer ) == 'O'
			oLayer:SetWinTitle( 'colPro', 'winPro', 'Produtos | U.C.M.: '+ cLastRun +' | U.C.R.: '+ iif( Empty( cLastRev ), 'N/A', cLastRev ) + cEntTit, 'line2' )
		endif
		// Entrega centralizada (MV_X_PNC23) com o cálculo individual por filial: avisa o risco de compra em dobro
		avEntCen()
	endif

Return aReturn

/*/{Protheus.doc} gtMain
Função para obter posição de um campo no grid principal (produtos)
@type function
@version 12.1.2410
@author Jean Carlos Pandolfo Saggin
@since 18/08/2025
@param cField, character, ID do campo
@return numeric, nFieldPos
/*/
static function gtMain( cField )
return aScan( aHeaPro, {|x| AllTrim(x[17]) == cField } )+2


/*/{Protheus.doc} betterSupplier
Função para identificar o melhor fornecedor com base no critério configurado
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 05/09/2024
@param cProduto, character, ID do produto
@param aConfig, array, vetor de configurações da central de compras
@return array, aRet[ cBetterSupplier, cBetterStore ]
/*/
static function betterSupplier( cProduto, aConfig, cFornece, cLoja )

	local aArea  := getArea()
	local aRet   := {"",""} as array
	local cQuery := "" as character
	local aRegs  := {} as array
	local nPrice := 0 as numeric
	local nLdTime := 0 as numeric

	default cFornece := ""
	default cLoja    := ""
	default cPedSol  := "1"

	if aConfig[22] == '1'		// Fabricante
		aRet := { RetField( 'SB1', 1, FWxFilial( 'SB1' ) + cProduto, 'B1_PROC' ),; 
				RetField( 'SB1', 1, FWxFilial( 'SB1' ) + cProduto, 'B1_LOJPROC' ) }
	else
		cQuery := qryAvgLt( cProduto, cFornece, cLoja )
		DBUseArea( .T., 'TOPCONN', TcGenQry(,,cQuery), 'REGFOR', .F., .T. )

		if !REGFOR->( EOF() )
			while ! REGFOR->( EOF() ) 
				nPrice  := priceSupplier( cProduto, REGFOR->A5_FORNECE, REGFOR->A5_LOJA )
				nLdTime := iif( REGFOR->( FieldPos( 'A2_X_LTIME' ) ) > 0 .AND. REGFOR->A2_X_LTIME > 0, REGFOR->A2_X_LTIME, REGFOR->PRAZOMEDIO )
				aAdd( aRegs, { REGFOR->A5_FORNECE,; 
								REGFOR->A5_LOJA,; 
								iif( nPrice == 0, 999999999.99, nPrice),; 
								nLdTime } )
				REGFOR->( DBSkip() )
			end
		endif
		REGFOR->( DBCloseArea() )

		if len( aRegs ) > 0
			if aConfig[20]	== '1'		// melhor preço
				aSort( aRegs,,,{ |x, y| x[3] < y[3] } )
			else						// melhor prazo de entrega
				aSort( aRegs,,,{ |x, y| x[4] < y[4] } )
			endif
			aRet := { aRegs[1][1], aRegs[1][2] }	
		endif
	
	endif

	restArea( aArea )
return aRet


/*/{Protheus.doc} qryAvgLt
Função para retornar a query que calcula o tempo médio de entrega de um produto com um fornecedor
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 4/22/2025
@param cProduto, character, ID do produto (obrigatório)
@param cFornece, character, ID do fornecedor (opcional)
@param cLoja, character, Loja do fornecedor (opcional)
@return character, cQuery
/*/
static function qryAvgLt( cProduto, cFornece, cLoja )

	local cQuery := "" as character

	default cFornece := "" 
	default cLoja    := "" 

	cQuery := "SELECT DISTINCT "
	cQuery += "   A5.A5_FORNECE, "
	cQuery += "   A5.A5_LOJA, "
	if SA2->( FieldPos( 'A2_X_LTIME' ) ) > 0
		cQuery += "   A2.A2_X_LTIME, "
	endif
	// cQuery += "   COALESCE(ROUND(( SUM(D1_TOTAL) - SUM(D1_DESC) ) / SUM(D1_QUANT), 2),0) VALORMEDIO, "
	if TCGetDB() == 'MSSQL'		// Conversao diferente quando banco for SQLServer
		cQuery += "   AVG(DATEDIFF(day,CONVERT(DATETIME,D1.D1_DTDIGIT,112),CONVERT(DATETIME,COALESCE(C7.C7_EMISSAO,D1.D1_DTDIGIT),112))) PRAZOMEDIO "
	else
		cQuery += "   AVG(TO_DATE(D1.D1_DTDIGIT,'YYYYMMDD') - TO_DATE(COALESCE(C7.C7_EMISSAO,D1.D1_DTDIGIT),'YYYYMMDD')) PRAZOMEDIO "
	endif
	cQuery += "FROM "+ RetSqlName( 'SA5' ) +" A5 "

	cQuery += "INNER JOIN "+ RetSqlName( 'SA2' ) +" A2 "
	cQuery += " ON A2.A2_COD     = A5.A5_FORNECE "
	cQuery += "AND A2.A2_LOJA    = A5.A5_LOJA "
	cQuery += "AND A2.A2_MSBLQL  <> '1' "		// Evita considerar fornecedores bloqueados
	cQuery += "AND A2.D_E_L_E_T_ = ' ' "

	cQuery += "LEFT JOIN "+ RetSqlName( 'SD1' ) +" D1 "
	cQuery += " ON D1.D1_TIPO    = 'N' "							// Apenas notas do tipo normal
	cQuery += "AND D1.D1_COD     = A5.A5_PRODUTO "				    // Apenas o produto selecionado
	cQuery += "AND D1.D1_FORNECE = A5.A5_FORNECE "
	cQuery += "AND D1.D1_LOJA    = A5.A5_LOJA "
	cQuery += "AND D1.D_E_L_E_T_ = ' ' "

	cQuery += "LEFT JOIN "+ RetSqlName( 'SC7' ) +" C7 "
	cQuery += " ON C7.C7_FILIAL  = D1.D1_FILIAL "
	cQuery += "AND C7.C7_NUM     = D1.D1_PEDIDO "
	cQuery += "AND C7.C7_ITEM    = D1.D1_ITEMPC "
	cQuery += "AND C7.D_E_L_E_T_ = ' ' "

	cQuery += "WHERE A5.A5_PRODUTO = '"+ cProduto +"' "				// Apenas o produto selecionado
	if ! Empty( cFornece )
		cQuery += " AND A5.A5_FORNECE = '"+ cFornece +"' "
	endif
	if ! Empty( cLoja )
		cQuery += " AND A5.A5_LOJA    = '"+ cLoja +"' "
	endif
	if ! Empty( cFornSM0 )
		cQuery += " AND A5.A5_FORNECE NOT IN ( "+ cFornSM0 +" ) "	// Desconsidera fornecedores que sejam empresas do mesmo grupo econômico
	endif
	cQuery += "  AND A5.D_E_L_E_T_ = ' ' "
	cQuery += "GROUP BY A5.A5_FORNECE, A5.A5_LOJA "

	// Se incluiu na query, precisa incluir no group by
	if SA2->( FieldPos( 'A2_X_LTIME' ) ) > 0
		cQuery += ", A2.A2_X_LTIME "
	endif

return cQuery

/*/{Protheus.doc} montaSM0
Monta a expressao IN (lista de codigos entre aspas separados por virgula) com os fornecedores que
sejam empresas do mesmo grupo economico (U_JSSUPSM0), para uso em NOT IN nas consultas que
desconsideram esses fornecedores (betterSupplier/qryAvgLt/querySupplyers). So desconsidera esses
fornecedores quando a filial NAO estiver configurada para considerar movimentacoes intra-grupo
(TRFFIL desativado, U_JSTRFFIL) - mesmo criterio ja usado para vendas/consumo em JSQRYSAI; quando
TRFFIL estiver ativo, devolve string vazia (nenhum fornecedor e desconsiderado).
@type function
@version 1.0
@author Visualize - Software e Inovacao
@since 03/08/2026
@return character, cRet
/*/
static function montaSM0()

	local aForSM0 := {} as array
	local cRet    := "" as character
	local nX      := 0 as numeric

	if U_JSTRFFIL( cFilAnt )
		return cRet
	endif

	aForSM0 := U_JSSUPSM0()
	for nX := 1 to len( aForSM0 )
		if ! Empty( cRet )
			cRet += ","
		endif
		cRet += "'"+ aForSM0[nX] +"'"
	next nX

return cRet

/*/{Protheus.doc} lastPrice
Função para verificar último preço de compra com o fornecedor para o produto
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 04/09/2024
@param cProd, character, ID do produto(obrigatório)
@param cFornece, character, ID do fornecedor (opcional)
@param cLoja, character, Loja do fornecedor (opcional)
@return numeric, nPrice
/*/
static function lastPrice( cProd, cFornece, cLoja )
	
	local nPrice := 0 as numeric
	local cQuery := "" as character

	default cFornece := ""
	default cLoja	 := ""

	// Consulta o último preço de compra do produto com o fornecedor
	cQuery := "      SELECT ROUND(( D1.D1_TOTAL - D1.D1_DESC ) / D1.D1_QUANT,2) VALNEG FROM "+ RetSqlName( 'SD1' ) +" D1 " + CEOL
	cQuery += "        WHERE D1.R_E_C_N_O_ = ( " + CEOL
	cQuery += "      SELECT MAX(D1.R_E_C_N_O_) FROM "+ RetSqlName( 'SD1' ) +" D1 " + CEOL
	cQuery += "      WHERE D1.D1_FILIAL "+ U_JSFILIAL( 'SD1', _aFil ) +" "+ CEOL 
	cQuery += "        AND D1.D1_COD     = '"+ cProd +"' " + CEOL
	// Verifica se veio fornnecedor e loja como parâmetro
	if !Empty( cFornece ) .and. !Empty( cLoja )
		cQuery += "        AND D1.D1_FORNECE = '"+ cFornece +"' " + CEOL
		cQuery += "        AND D1.D1_LOJA    = '"+ cLoja +"' " + CEOL
	endif
	cQuery += "        AND D1.D1_TIPO    = 'N' " + CEOL
	cQuery += "        AND D1.D_E_L_E_T_ = ' ') "

	DBUseArea( .T., 'TOPCONN', TcGenQry(,,cQuery), 'LAST', .F., .T. )
	if !LAST->( EOF() )
		nPrice := LAST->VALNEG
	endif
	LAST->( DbCloseArea() )

return nPrice

/*/{Protheus.doc} x
Função para cálculo do LeadTime do produto x fornecedor
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 04/09/2024
@param cProduto, character, ID do produto (opcional)
@param cFornece, character, ID do fornecedor (opcional)
@param cLoja, character, Loja do fornecedor (opcional)
@return numeric, nLdTime
/*/
static function calcLt( cProduto, cFornece, cLoja )
	
	local nLdTime := 0 as numeric
	local cQuery  := "" as character
	local nDocs   := 0 as numeric
	local nDias   := 0 as numeric
	local nLdTmFo := 1 as numeric
	local lPA     := .F. as logical
	
	default cProduto := ""
	default cFornece := ""
	default cLoja	 := ""

	// Se o produto, fornecedor e loja estiverem vazios, não executa processamento do cálculo
	if Empty( cProduto ) .and. Empty( cFornece ) .and. Empty( cLoja )
		return nLdTime
	elseif ! Empty( cProduto )
		lPA := U_JSISPA( cProduto )
	endif

	if lPA
		cQuery := "SELECT C2.C2_DATRF D1_DTDIGIT, C2.C2_EMISSAO C7_EMISSAO FROM "+ RetSqlName( "SC2" ) +" C2 " + CEOL
		cQuery += "WHERE C2.C2_FILIAL  "+ U_JSFILIAL( 'SC2', _aFil ) +" " + CEOL
		cQuery += "  AND C2.C2_PRODUTO = '"+ cProduto +"' " + CEOL
		cQuery += "  AND C2.C2_DATRF   >= '"+ DtoS( Date()-DIAS_LT_FOR ) +"' " + CEOL
		cQuery += "  AND C2.D_E_L_E_T_ = ' ' " + CEOL
	else
		// Verifica se o campo existe no cadastro do fornecedor
		if SA2->( FieldPos( 'A2_X_LTIME' ) ) > 0 .and. SA2->A2_X_LTIME > 0
			nLdTmFo := RetField( 'SA2', 1, FWxFilial( 'SA2' ) + cFornece + cLoja, 'A2_X_LTIME' )
		endif

		// Consulta os pedidos de compra para identificar o lead-time do produto com o fornecedor
		cQuery := "SELECT D1.D1_DTDIGIT, COALESCE(C7.C7_EMISSAO,'        ') C7_EMISSAO FROM "+ RetSqlName( 'SD1' ) +" D1 " + CEOL
		
		cQuery += "LEFT JOIN "+ RetSqlName( 'SC7' ) +" C7 " + CEOL
		cQuery += " ON C7.C7_FILIAL "+ U_JSFILIAL( 'SC7', _aFil ) +" "+ CEOL
		cQuery += "AND C7.C7_NUM     = D1.D1_PEDIDO " + CEOL
		cQuery += "AND C7.C7_ITEM    = D1.D1_ITEMPC " + CEOL
		cQuery += "AND C7.D_E_L_E_T_ = ' ' " + CEOL

		cQuery += "WHERE D1.D1_FILIAL "+ U_JSFILIAL( 'SD1', _aFil ) +" "+ CEOL
		
		if !Empty( cProduto )
			cQuery += "  AND D1.D1_COD     = '"+ cProduto +"' " + CEOL
		endif

		if ! Empty( cFornece ) 
			cQuery += "  AND D1.D1_FORNECE = '"+ cFornece +"' " + CEOL 
		endif

		if ! Empty( cLoja )
			cQuery += "  AND D1.D1_LOJA    = '"+ cLoja +"' " + CEOL
		endif

		cQuery += "  AND D1.D1_DTDIGIT >= '"+ DtoS( Date()-DIAS_LT_FOR ) +"' " + CEOL				// Pedidos de compra apenas do último ano
		cQuery += "  AND D1.D1_TES     <> '   ' " + CEOL
		cQuery += "  AND D1.D1_TIPO    = 'N' " + CEOL
		cQuery += "  AND D1.D_E_L_E_T_ = ' ' " + CEOL
	endif

	DBUseArea( .T., 'TOPCONN', TcGenQry(,,cQuery), 'LTIME', .F., .T. )
	
	// Converte os campos em Data
	TCSetField( 'LTIME','D1_DTDIGIT', 'D' )
	TcSetField( 'LTIME','C7_EMISSAO', 'D' )

	if !LTIME->( EOF() )
		while !LTIME->( EOF() )
			nDocs++
			nDias += LTIME->D1_DTDIGIT - iif( Empty( LTIME->C7_EMISSAO ), LTIME->D1_DTDIGIT-nLdTmFo, LTIME->C7_EMISSAO )
			LTIME->( DbSkip() )
		end
		nLdTime := Round(nDias/nDocs,0)
	endif
	LTIME->( DbCloseArea() )

return nLdTime

/*
+-----------------+-------------------------+---------------------------------+-------------------+
| Fonte: GMPAICOM | Funcao:  fEvents        | Autor: Jean Carlos P. Saggin    |  Data: 09.07.2019 |
+-----------------+-------------------------+---------------------------------+-------------------+
| Descricao: Função para analisar eventos que podem sofrer variações e influenciar na estratégia  |
|            de compras.                                                                          |
+-------------------------------------------------------------------------------------------------+
| Parametros recebidos: cProduto, aColPrd                                                         |
| cProduto: Quando se deseja visualizar todos os eventos de um produto, o mesmo virá especificado |
| aColPrd: Quando o produto vier especificado via parâmetro, a função vai retornar conteúdo para  |
|          essa variável.                                                                         |
+-------------------------------------------------------------------------------------------------+
| Retorno da funcao: Nil                                                                          |
+-------------------------------------------------------------------------------------------------+  
*/
Static Function fEvents( cProduto, aColPrd, cExpr )
	
	Local aArea   := FORTMP->( GetArea() )
	Local cQuery  := ""
	Local aEveAnt := {}
	local aExpr   := {}
	local nExpr   := 0
	
	Default cProduto := ""
	Default aColPrd  := Nil
	default cExpr    := ""
	
	// Guarda status atual da variável de eventos pendentes
	if Len( aEvePen ) > 0
		aEveAnt := aClone( aEvePen )
		aEvePen := {}
	EndIf
	
	if !Empty( cExpr )
		cExpr := AllTrim( Upper( cExpr ) )
		aExpr := StrTokArr( cExpr, ' ' ) 
	endif 

	// Comando para leitura dos eventos para que comprador tome providências
	cQuery := "SELECT " + CEOL
	cQuery += cZB3 +".FILIAL, "+ CEOL
	cQuery += cZB3 +".DTREF, "+ cZB3 +".PROD, B1.B1_DESC, " + CEOL
	cQuery += cZB3 +".MSG, "+ cZB3 +".JUSTIF "
	cQuery += "FROM "+ cZB3 +" "+ cZB3 +" " + CEOL

    cQuery += "INNER JOIN "+ RetSqlName( 'SB1' ) +" B1 " + CEOL
    cQuery += " ON B1.B1_FILIAL  "+ U_JSFILIAL( 'SB1', _aFil ) +" "+ CEOL
    cQuery += "AND B1.B1_COD     = "+ cZB3 +".PROD " + CEOL
	if Len( aExpr ) > 0
		for nExpr := 1 to len( aExpr )
			cQuery += iif( !Empty( aExpr[ nExpr ] ), "AND B1.B1_DESC LIKE '%"+ AllTrim( aExpr[nExpr] ) +"%' " + CEOL, "" )
		next
	endif
    cQuery += "AND B1.D_E_L_E_T_ = ' ' " + CEOL
    
    // Liga com tabela de produtos a serem ignorados
    cQuery += "LEFT JOIN "+ RetSqlName( cZB6 ) +" "+ cZB6 +" "+ CEOL
    cQuery += " ON "+ cZB6 +"."+ cZB6 +"_FILIAL "+ U_JSFILIAL( cZB6, _aFil ) +" "+ CEOL
    cQuery += "AND "+ cZB6 +"."+ cZB6 +"_PROD   = "+ cZB3 +".PROD " + CEOL
    cQuery += "AND "+ cZB6 +"."+ cZB6 +"_DTLIM  >= '"+ DtoS( Date() ) +"' " + CEOL
    cQuery += "AND "+ cZB6 +".D_E_L_E_T_ = ' ' " + CEOL
    
    cQuery += "WHERE "+ cZB3 +".FILIAL " + "= '"+cFilAnt+"'" +" "+ CEOL
    cQuery += "  AND "+ cZB3 +".AVISO  = 'S' " + CEOL
    
    if Empty( cProduto )
    	// Quando o produto não vier especificado, lê todas as notificações pendentes
    	cQuery += "  AND "+ cZB3 +".JUSTIF = '"+ Space( 3 ) +"' " + CEOL
    	// Apenas produtos que não estão para serem desconsiderados
    	cQuery += "  AND COALESCE( "+ cZB6 +"."+ cZB6 +"_PROD, ' ' ) = ' ' " + CEOL
    Else
    	// Quando produto vier preenchido, lë todos os eventos relacionados a ele, indiferente se o evento foi ou não solucionado.
    	cQuery += "  AND "+ cZB3 +".PROD   = '"+ cProduto +"' " + CEOL
    EndIf
    cQuery += "  AND "+ cZB3 +".D_E_L_E_T_ = ' ' " + CEOL
    cQuery += "ORDER BY "+ cZB3 +".DTREF, B1.B1_DESC " + CEOL
    
    TcQuery cQuery New Alias "EVETMP"
    DbSelectArea( 'EVETMP' )
    
    TcSetField( "EVETMP", 'DTREF', 'D' )
    
    EVETMP->( DbGoTop() )
    
    if !EVETMP->( EOF() )
    	aEvePen := {}
    	While !EVETMP->( EOF() )
    		
    		aAdd( aEvePen, { EVETMP->( FieldGet( FieldPos( 'FILIAL' ) ) ),;
							 EVETMP->( FieldGet( FieldPos( 'DTREF' ) ) ),;
    		                 EVETMP->( FieldGet( FieldPos( 'PROD' ) ) ),;
    		                 EVETMP->B1_DESC,;
    		                 EVETMP->( FieldGet( FieldPos( 'MSG' ) ) ),;
    		                 .F. } )
    		
    		EVETMP->( DbSkip() )
    	EndDo
    EndIf
	
	EVETMP->( DbCloseArea() )
	
	// Verifica se a informação que deve retornar é referente a um único produto
	if !Empty( cProduto )
		aColPrd := aClone( aEvePen )	// Atribui o conteúdo de aEvePen para o vetor específico do produto
		aEvePen := aClone( aEveAnt )	// Devolve o conteúdo de aEnvPen de quando iniciou o processamento
	EndIf
	
	RestArea( aArea )
Return ( Nil )

/*/{Protheus.doc} JSMRKPRO
Função para marcar produtos do browse através de outros fontes
@type function
@version 12.1.2510
@author Jean Carlos Pandolfo Saggin
@since 19/05/2026
@param aData, array, vetor de dados dos produtos
@param oBrw, object, browse que está comportando os dados
/*/
user function JSMRKPRO( aData, oBrw )
return fMarkPro( aData, oBrw )

/*/{Protheus.doc} fMarkPro
Função para marcar/desmarcar registros das linhas do browse de produtos
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 21/06/2024
/*/
Static Function fMarkPro( aData, oBrw )
	
	local cForLoj   := "" as character
	local lInclui   := .F. as logical
	local lUsaFrete := X3Uso( GetSX3Cache( 'C7_VALFRE' , 'X3_USADO' ) )
	local aLinCar   := {} as array
	local nFil      := 0 as numeric
	local aLinFil   := {} as array
	local cFilHist  := cFilAnt
	local nQtdSeg   := 0 as numeric
	local nPrcSeg   := 0 as numeric
	local cSegUM    := "" as character
	local cTpFator  := "" as character
	local nFator    := 0 as numeric
	local lPA       := .F. as logical
	local aBkpPro   := {} as array
	local aBkpFull  := {} as array
	local aBkpFil   := {} as array
	local lShowMP   := isInCallStack( 'showMP' )
	local nFound    := 0 as numeric
	local lCentral  := entCent() as logical		// Compra multi-filial com entrega centralizada na filial corrente (MV_X_PNC23)
	local nLinCar   := 0 as numeric
	
	default aData   := aColPro
	default oBrw    := oBrwPro

	aBkpPro  := aClone( aColPro )
	aBkpFull := aClone( aFullPro )
	aBkpFil  := aClone( _aProdFil )

	if lShowMP
		_aProdFil := aClone( aData )
		aEval( _aProdFil, {|x| aAdd(x, cFilAnt ) } )
	endif

	// Verifica se o produto marcado/desmarcado é um PA (ou produto intermediário que contenha estrutura de produção)
	lPA := U_JSISPA( aData[oBrw:nAt][nPosPrd] )

	// Valida se a quantidade do produto sinalizado é maior que zero
	if ! aData[oBrw:At()][nPosNec] > 0
		Hlp( 'QUANTIDADE ZERO',; 
			'A quantidade a ser comprada/produzida do produto '+ AllTrim( aData[oBrw:At()][nPosPrd] ) +' é "zero"',;
			'Não é possível gerar demanda de compra/produção sem definir uma quantidade!' )
		Return Nil 
	elseif ( Empty( aData[oBrw:At()][nPosFor] ) .or. Empty( aData[oBrw:At()][nPosLoj] ) ) .and. _cPedSol == '1' .and. !lPA
		if Empty( U_JSSUPPLY( .T. /* lForce */ ) )
			Hlp( 'NO_SUPPLYER',;
				 'Não é possível enviar um produto ao carrinho de compras sem antes definir o fornecedor',;
				 'Utilize o atalho F4, selecione um dos fornecedores com vínculo ao produto e tente novamente.' )
			Return Nil
		endif
	endif

	if Len( aData ) > 0 .and. !Empty( aData[oBrw:nAt][nPosPrd] )
		if ! lShowMP 
			aData[oBrw:nAt][nPosChk] := ! aData[oBrw:nAt][nPosChk]
		endif
		if aData[oBrw:nAt][nPosChk]

			if lPA
				
				// Adiciona nova PA à tabela temporária
				RecLock( 'TMPSC2', .T. )
				TMPSC2->MARK       := .T.
				TMPSC2->C2_PRODUTO := aData[oBrw:nAt][nPosPrd]
				TMPSC2->B1_DESC    := aData[oBrw:nAt][nPosDes]
				TMPSC2->C2_UM      := aData[oBrw:nAt][nPosUnM]
				TMPSC2->C2_QUANT   := aData[oBrw:nAt][nPosNec]
				TMPSC2->( MsUnlock() )

			else

				// Busca dados da segunda unidade de medida do produto
				cSegUM   := RetField( 'SB1', 1, FWxFilial( 'SB1' ) + aData[oBrw:nAt][nPosPrd], 'B1_SEGUM' )
				cTpFator := RetField( 'SB1', 1, FWxFilial( 'SB1' ) + aData[oBrw:nAt][nPosPrd], 'B1_TIPCONV' )
				nFator   := RetField( 'SB1', 1, FWxFilial( 'SB1' ) + aData[oBrw:nAt][nPosPrd], 'B1_CONV' )
				
				// Verifica se o produto já não está relacionado ao carrinho... se estiver, mantém apenas uma linha, apenas somas as quantidades e valores
				nFound := aScan( aCarCom, {|x| x[carPos('C7_PRODUTO')] == aData[oBrw:nAt][nPosPrd] } )
				if nFound > 0
					aCarCom[nFound][carPos("QUANT")] += aData[oBrw:nAt][nPosNec]
					aCarCom[nFound][carPos("TOTAL")] += aData[oBrw:nAt][nPosNec] * iif( aData[oBrw:nAt][nPosNeg] > 0, aData[oBrw:nAt][nPosNeg], aCarCom[nFound][carPos("PRECO")] )
					aCarCom[nFound][carPos("PRECO")] := aCarCom[nFound][carPos("TOTAL")] / aCarCom[nFound][carPos("QUANT")]
					nQtdSeg := ConvUM( aData[oBrw:nAt][nPosPrd],; 
										aCarCom[nFound][carPos("QUANT")],;
										0 /* nQtdSeg */,;
										2 /* nRetQtd */ )
					aCarCom[nFound][carPos("QTSEGUM")]  := nQtdSeg
					aCarCom[nFound][carPos("VALSEGUM")] := aCarCom[nFound][carPos("TOTAL")] / nQtdSeg

					// Prepara vetores para carrinho de compra por produto e por filial
					for nFil := 1 to len( _aFil )
						cFilAnt := _aFil[nFil]
						nProdFil := aScan( _aProdFil, {|x| x[nPosPrd] == aData[oBrw:nAt][nPosPrd] .and. x[len(x)] == AllTrim(_aFil[nFil]) } )
						if ! lCentral .and. nProdFil > 0 .and. _aProdFil[nProdFil][nPosNec] > 0
							// Soma na linha que o produto já tiver no carrinho desta filial (ex.: matéria-prima incluída de novo pela tela
							// de MPs) ou cria a linha - antes era sempre criada uma nova linha, duplicando o produto no pedido
							carAdd( aCarCom[nFound], _aProdFil[nProdFil][nPosNec], aData[oBrw:nAt][nPosNeg], _aFil[nFil] )
						endif
						// Atualiza perfil de cálculo do produto automaticamente para que o sistema saiba qual perfil de cálculo o produto utiliza
						// durante os recálculos feitos de maneira automática
						DBSelectArea( 'SB1' )
						SB1->( DBSetOrder( 1 ) )
						if SB1->( DBSeek( FWxFilial( 'SB1' ) + aData[oBrw:nAt][nPosPrd] ) )
							if ! SB1->B1_X_PERCA == cPerfil
								RecLock( 'SB1', .F. )
								SB1->B1_X_PERCA := cPerfil
								SB1->( MsUnlock() )
							endif
						endif
					next nFil
					cFilAnt := cFilHist
					// Entrega centralizada (MV_X_PNC23): a demanda incluída soma na linha única do produto na filial corrente
					if lCentral
						carAdd( aCarCom[nFound], aData[oBrw:nAt][nPosNec], aData[oBrw:nAt][nPosNeg], cFilHist )
					endif

					lInclui := .F.
				else
					aAdd( aLinCar, aData[oBrw:nAt][nPosPrd] ) 
					aAdd( aLinCar, aData[oBrw:nAt][nPosDes] )
					aAdd( aLinCar, aData[oBrw:nAt][nPosUnM] )
					aAdd( aLinCar, aData[oBrw:nAt][nPosNec] )
					aAdd( aLinCar, aData[oBrw:nAt][nPosNeg] )
					aAdd( aLinCar, aData[oBrw:nAt][nPosNec]*aData[oBrw:nAt][nPosNeg] )
					aAdd( aLinCar, Date() )
					aAdd( aLinCar, Date() + aData[oBrw:nAt][nPosLdT] )
					aAdd( aLinCar, iif( !Empty( aConfig[26] ), aConfig[26], RetField( 'SB1', 1, xFilial( 'SB1' ) + aData[oBrw:nAt][nPosPrd], 'B1_LOCPAD' ) ) )
					aAdd( aLinCar, Space( 250 ) )						// Observações do pedido
					aAdd( aLinCar, cSegUM )
					nQtdSeg := ConvUM( aData[oBrw:nAt][nPosPrd],; 
										aData[oBrw:nAt][nPosNec],;
										0 /* nQtdSeg */,;
										2 /* nRetQtd */ )
					aAdd( aLinCar, nQtdSeg )
					if nQtdSeg > 0
						if cTpFator == 'M'
							nPrcSeg := ( aData[oBrw:nAt][nPosNeg] / nFator ) * nQtdSeg
						else
							nPrcSeg := ( aData[oBrw:nAt][nPosNeg]* nFator ) * nQtdSeg
						endif
					else
						nPrcSeg := 0
					endif
					aAdd( aLinCar, Round( nPrcSeg, 2 ) )
					aAdd( aLinCar, Space( TAMSX3( 'C7_CC'  )[1] ) /* cCC */ )
					aAdd( aLinCar, RetField( 'SB1', 1, xFilial( 'SB1' ) + aData[oBrw:nAt][nPosPrd], 'B1_IPI' ) )
					aAdd( aLinCar, 0 )		// Valor desconto
					aAdd( aLinCar, aData[oBrw:nAt][nPosFor] )
					aAdd( aLinCar, aData[oBrw:nAt][nPosLoj] )

					if lUsaFrete
						aAdd( aLinCar, 0 )
					endif
					aAdd( aLinCar, .F. )

					// Prepara vetores para carrinho de compra por produto e por filial
					for nFil := 1 to len( _aFil )
						cFilAnt := _aFil[nFil]
						nProdFil := aScan( _aProdFil, {|x| x[nPosPrd] == aLinCar[carPos('C7_PRODUTO')] .and. x[len(x)] == AllTrim(_aFil[nFil]) } )
						if ! lCentral .and. nProdFil > 0 .and. _aProdFil[nProdFil][nPosNec] > 0
							aLinFil     := aClone( aLinCar )
							aLinFil[carPos('QUANT')]  := _aProdFil[nProdFil][nPosNec]
							aLinFil[carPos('TOTAL')]  := aLinFil[carPos('QUANT')] * aLinFil[carPos('PRECO')]
							aLinFil[carPos('C7_LOCAL')]  := iif( !Empty( aConfig[26] ), aConfig[26], RetField( 'SB1', 1, FWxFilial( 'SB1' ) + aLinFil[carPos('C7_PRODUTO')], 'B1_LOCPAD' ) )
							nQtdSeg     := ConvUM( aData[oBrw:nAt][nPosPrd],; 
													aLinFil[carPos('QUANT')],;
													0 /* nQtdSeg */,;
													2 /* nRetQtd */ )
							aLinFil[carPos('QTSEGUM')] := nQtdSeg 
							if nQtdSeg > 0
								nPrcSeg := aLinFil[carPos('TOTAL')] / nQtdSeg
							else
								nPrcSeg := 0
							endif
							aLinFil[carPos('VALSEGUM')]   := Round( nPrcSeg, 2 )
							aAdd( aLinFil, _aFil[nFil] )

							aAdd( aCarFil, aClone( aLinFil ) )
							aLinFil := {}
						endif
						// Atualiza perfil de cálculo do produto automaticamente para que o sistema saiba qual perfil de cálculo o produto utiliza
						// durante os recálculos feitos de maneira automática
						DBSelectArea( 'SB1' )
						SB1->( DBSetOrder( 1 ) )
						if SB1->( DBSeek( FWxFilial( 'SB1' ) + aData[oBrw:nAt][nPosPrd] ) )
							if ! SB1->B1_X_PERCA == cPerfil
								RecLock( 'SB1', .F. )
								SB1->B1_X_PERCA := cPerfil
								SB1->( MsUnlock() )
							endif
						endif
					next nFil
					cFilAnt := cFilHist
					// Entrega centralizada (MV_X_PNC23): no lugar das linhas por filial do laço acima, uma única linha na filial
					// corrente com a demanda somada de todas as filiais selecionadas
					if lCentral
						carAdd( aLinCar, aData[oBrw:nAt][nPosNec], aData[oBrw:nAt][nPosNeg], cFilHist )
					endif

					aAdd( aCarCom, aClone( aLinCar ) )
					aLinCar := {}

					lInclui := .T.

				endif
				cForLoj := aData[oBrw:nAt][nPosFor] + aData[oBrw:nAt][nPosLoj]
			endif
		Elseif !lShowMP
			if lPA
				
				// Elimina PA da tabela temporária
				DBSelectArea( 'TMPSC2' )
				TMPSC2->( DBSetOrder( 1 ) )
				if TMPSC2->( DBSeek( aData[oBrw:nAt][nPosPrd] ) )
					RecLock( 'TMPSC2', .F. )
					TMPSC2->( DbDelete() )
					TMPSC2->( MsUnlock() )
				endif

			else
				// Elimina do carrinho todas as linhas do produto, em qualquer filial: a linha única da entrega centralizada
				// (MV_X_PNC23) e também as de filiais retiradas da seleção depois da marcação, que antes ficavam no carrinho e
				// iam para o pedido mesmo com o produto desmarcado
				nLinCar := aScan( aCarFil, {|x| x[carPos('C7_PRODUTO')] == aData[oBrw:nAt][nPosPrd] } )
				while nLinCar > 0
					aDel( aCarFil, nLinCar )
					aSize( aCarFil, len( aCarFil )-1 )
					nLinCar := aScan( aCarFil, {|x| x[carPos('C7_PRODUTO')] == aData[oBrw:nAt][nPosPrd] } )
				end

				cForLoj := aData[oBrw:nAt][nPosFor] + aData[oBrw:nAt][nPosLoj]
				aDel( aCarCom, aScan( aCarCom, {|x| x[carPos('C7_PRODUTO')] == aData[oBrw:nAt][nPosPrd] } ) ) 
				aSize( aCarCom, Len( aCarCom )-1 )
				lInclui := .F.
				
			endif

		EndIf
		
		if lPA
			btnOpRefr()
		else
			// Clona a linha assim que houver uma marcação/desmarcação
			if ! lShowMP
				aFullPro[ aScan( aFullPro, {|x| x[nPosPrd] == aData[oBrw:At()][nPosPrd] } ) ] := aClone( aData[oBrw:At()] )
			endif
			checkForn( SubStr(cForLoj, 01, TAMSX3('A2_COD')[1] ),  SubStr(cForLoj, TAMSX3('A2_COD')[1]+1, TAMSX3('A2_LOJA')[1] ) )
		endif
	EndIf
	
	cFilAnt := cFilHist

	// Restaura o conteúdo das variáveis
	if lShowMP
		aColPro   := aClone( aBkpPro )
		aFullPro  := aClone( aBkpFull )
		_aProdFil := aClone( aBkpFil )
	endif

	if ! isInCallStack( 'U_GMINDPRO' )
		saveData( 'carrinho', aCarCom, aHeaCar, .F. /* lFlush */ )
		saveData( 'carrinho_filial', aCarFil, aHeaCar )
	endif

	oBrwFor:UpdateBrowse()
	oBrw:LineRefresh()
	if ! ssWebOn()
		oBrw:oBrowse:SetFocus()
	endif
	
Return ( Nil )

/*/{Protheus.doc} PCOMVLD
Função de validação de alterações dos dados do grid
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 7/17/2019z
@return logical, lRet
/*/
User Function PCOMVLD()
	
	Local lReturn   := .T.
	Local aVetPrd   := {}
	Local cQuery    := ""
	Local aChvSC7   := {}
	Local nQtdSC7   := 0
	Local aCab      := aLin := aIte := aColPd := aHdr := aFld := {}
	Local oPedidos  := Nil
	Local oBtnFec   := Nil
	Local oDlgOpc   := Nil
	Local cStlBtn   := ""
	Local oNewGrid  := 0
	Local nPosNum   := 0
	local nPosIte   := 0 
	Local nX        := 0
	local nLeadTime := 0  as numeric
	local cLeadTime := 0  as character
	local nPrjEst   := 0  as numeric
	local nDurPrv   := 0  as numeric
	local aInfPrd   := {} as array
	local nQtdCom   := 0  as numeric
	local nAux      := 0 as numeric
	local nEstSeg   := 0 as numeric
	local cTabPrc   := "" as character
	local nY        := 0 as numeric
	local cProduto  := "" as character
	local cField    := ssColId()		// Coluna posicionada na grade (interface clássica) ou campo informado pela nova interface
	local lGrvInd   := .F. as logical
	local cPrdAlt   := "" as character
	local nLinCar   := 0 as numeric
	
	Private oBtnSel     := Nil
	Private lMsErroAuto := .F.

	if oBrwPro:oBrowse != Nil
		// Estoque mínimo/máximo: tratado por completo em grvMinMax - em cada filial de destino, indicador de produto (SBZ)
		// quando existir, senão cadastro geral (SB1), mesma regra da leitura em U_JSQRYINF. Com mais de uma filial
		// selecionada, pergunta se a alteração vale para a filial atual ou para todas as filiais selecionadas e, se a
		// gravação também for alterar outras filiais (tabela compartilhada), avisa quais são e pede confirmação
		if cField $ 'B1_EMIN|B1_EMAX'
			lGrvInd := grvMinMax( cField, aColPro[oBrwPro:nAt][nPosPrd], aColPro[oBrwPro:At()][gtMain(cField)], @lReturn )
		endif
		DbSelectArea( 'SB1' )
		if ! lGrvInd .and. SB1->( FieldPos( cField ) ) > 0
			SB1->( DbSetOrder( 1 ) )
			
			If DbSeek( FWxFilial( 'SB1' ) + aColPro[oBrwPro:nAt][nPosPrd] )
				
				// Compara a informação em memória com a informação gravada no cadastro do produto pra ver se é diferente
				if ( &( 'SB1->'+ cField ) != aColPro[oBrwPro:At()][gtMain(cField)] )  

					aAdd( aVetPrd, { "B1_FILIAL", xFilial( 'SB1' ), Nil } )
					aAdd( aVetPrd, { "B1_COD"   , aColPro[oBrwPro:nAt][nPosPrd], Nil } )
					aAdd( aVetPrd, { cField, aColPro[oBrwPro:At()][gtMain(cField)], Nil } )

					lMsErroAuto := .F.
					MSExecAuto({|x, y| Mata010(x, y)}, aVetPrd, 4 )
					
					If lMsErroAuto
						lReturn := !lMsErroAuto
						MostraErro()
					else
						aFullPro[ aScan( aFullPro, {|x| x[nPosPrd] == aColPro[oBrwPro:nAt][nPosPrd] } ) ] := aClone( aColPro[oBrwPro:nAt] )
					EndIf
					
				EndIf
				
			EndIf
			
		EndIf

		if cField == "A5_FORNECE"	// Quando a alteração for em um fornecedor
			
			// Apenas atualiza dados do fornecedor e da relação de produto x fornecedor quando o conteúdo do campo não for vazio
			if ! Empty( aColPro[oBrwPro:At()][nPosFor] )

				// Loja do fornecedor
				aColPro[oBrwPro:At()][nPosLoj] := SA2->A2_LOJA
				checkForn( aColPro[oBrwPro:At()][nPosFor], aColPro[oBrwPro:At()][nPosLoj] )

				// Atualiza o vínculo entre produto e fornecedor, quando necessário
				updProFor( aColPro[oBrwPro:nAt][nPosPrd] /* cProduto */,;
						aColPro[oBrwPro:At()][nPosFor] /* cFornece */,;
						aColPro[oBrwPro:At()][nPosLoj] /* cLoja */ )

				// Atualiza o código do produto no novo fornecedor (A5_CODPRF) - fica em branco se não
				// existir vínculo SA5 para o fornecedor/loja recém-selecionado
				aColPro[oBrwPro:At()][nPosCPF] := RetField( 'SA5', 1, FWxFilial('SA5') + aColPro[oBrwPro:At()][nPosFor] + aColPro[oBrwPro:At()][nPosLoj] + aColPro[oBrwPro:nAt][nPosPrd], 'A5_CODPRF' )
				// Mesmo fornecedor em todas as filiais do produto (como na troca pelo F4 - U_JSSUPPLY): sem isso, as buscas por
				// produto, filial e fornecedor no vetor por filial falhavam depois da troca feita direto na grid
				aEval( idxProd( aColPro[oBrwPro:nAt][nPosPrd] ), {|x| _aProdFil[x][nPosFor] := aColPro[oBrwPro:At()][nPosFor], _aProdFil[x][nPosLoj] := aColPro[oBrwPro:At()][nPosLoj], _aProdFil[x][nPosCPF] := aColPro[oBrwPro:At()][nPosCPF] } )
				aFullPro[ aScan( aFullPro, {|x| x[nPosPrd] == aColPro[oBrwPro:nAt][nPosPrd] } ) ] := aClone( aColPro[oBrwPro:nAt] )

				// Quando usuário não alterou o preço negociado, atualiza o conteúdo do campo do preço conforme tabela de preço do novo fornecedor ou preço historico do novo fornecedor
				if aColPro[oBrwPro:nAt][nPosUlt] == aColPro[obrwPro:nAt][nPosNeg]

					aColPro[oBrwPro:nAt][nPosUlt] := priceSupplier( aColPro[ oBrwPro:nAt ][ nPosPrd ], aColPro[oBrwPro:At()][nPosFor], aColPro[oBrwPro:At()][nPosLoj] )
					aColPro[obrwPro:nAt][nPosNeg] := aColPro[oBrwPro:nAt][nPosUlt]
					// Ajusta também o vetor de backup para que, em caso de restauração, a informação esteja atualizada
					aFullPro[ aScan( aFullPro, {|x| x[nPosPrd] == aColPro[ oBrwPro:nAt ][ nPosPrd ] } ) ] := aClone( aColPro[ oBrwPro:nAt ] )
					// Se o produto já estiver no carrinho de compras, ajusta o valor também no carrinho
					if aScan( aCarCom, {|x| AllTrim( x[carPos('C7_PRODUTO')] ) == AllTrim( aColPro[ oBrwPro:nAt ][ nPosPrd ] ) } ) > 0
						aCarCom[ aScan( aCarCom, {|x| AllTrim( x[carPos('C7_PRODUTO')] ) == AllTrim( aColPro[ oBrwPro:nAt ][ nPosPrd ] ) } ) ][ carPos('PRECO') ] := aColPro[obrwPro:nAt][nPosNeg]
						aCarCom[ aScan( aCarCom, {|x| AllTrim( x[carPos('C7_PRODUTO')] ) == AllTrim( aColPro[ oBrwPro:nAt ][ nPosPrd ] ) } ) ][ carPos('TOTAL') ] := aColPro[oBrwPro:At()][nPosNec] * aColPro[oBrwPro:nAt][nPosNeg]
					endif
					// Preço do novo fornecedor em todas as filiais do produto e nas linhas do produto no carrinho, com o total pela
					// quantidade de cada linha (inclusive a linha única da entrega centralizada - MV_X_PNC23)
					aEval( idxProd( aColPro[oBrwPro:nAt][nPosPrd] ), {|x| _aProdFil[x][nPosNeg] := aColPro[oBrwPro:At()][nPosNeg], _aProdFil[x][nPosUlt] := aColPro[oBrwPro:At()][nPosUlt] } )
					carPrc( aColPro[oBrwPro:nAt][nPosPrd], aColPro[oBrwPro:At()][nPosNeg] )

				endif

			endif

		endif

		if cField == "A5_CODPRF"					// Alteração do código do produto no fornecedor

			updProFor( aColPro[oBrwPro:nAt][nPosPrd] /* cProduto */,;
					aColPro[oBrwPro:At()][nPosFor] /* cFornece */,;
					aColPro[oBrwPro:At()][nPosLoj] /* cLoja */,;
					.F. /* lRemover */,;
					aColPro[oBrwPro:At()][nPosCPF] /* cCodPrF */ )
			aFullPro[ aScan( aFullPro, {|x| x[nPosPrd] == aColPro[oBrwPro:nAt][nPosPrd] } ) ] := aClone( aColPro[oBrwPro:nAt] )

		endif

		if cField == 'PRCVEN'						// Alteração do preço de tabela direto na grid principal (mesma trava de permissão de "Aplicar" na Formação de Preços)

			cTabPrc := PADR( SuperGetMV( 'MV_TABPAD',,Space(TAMSX3('DA1_CODTAB')[1]) ), TAMSX3('DA0_CODTAB')[1], ' ' )
			// PE para substituir produto que vai receber o preço calculado pela rotina de formação de preços
			// Utilizado para os casos em que o preço de venda é calculado sobre o custo da matéria-prima, mas o produto que é vendido é o PA
			if ExistBlock( 'PEPNC06' )
				cPrdAlt := ExecBlock( 'PEPNC06', .F., .F., aColPro[oBrwPro:nAt][nPosPrd] )
				if ! ValType( cPrdAlt ) == 'C' .or. Empty( cPrdAlt ) .or. !ExistCpo( "SB1", cPrdAlt, 1)
					cPrdAlt := aColPro[oBrwPro:nAt][nPosPrd]
				else
					// Altera o preço para o produto que veio do PE
					priceAdjust( cTabPrc, cPrdAlt, aColPro[oBrwPro:nAt][nPosPVe] )					
				endif
			else
				cPrdAlt := aColPro[oBrwPro:nAt][nPosPrd]
			endif
			// Altera o preço também do produto alterado na grid principal
			priceAdjust( cTabPrc, aColPro[oBrwPro:nAt][nPosPrd], aColPro[oBrwPro:nAt][nPosPVe] )

		endif

		if cField == 'NECCOMP'						// Alteração no campo de necessidade de compra
			
			if aScan( aCarCom, {|x| AllTrim( x[carPos('C7_PRODUTO')] ) == AllTrim( aColPro[ oBrwPro:nAt ][ nPosPrd ] ) } ) > 0

				// Quando a compra não for multi-filial, foi permitida a edição diretamente no grid principal
				if len( _aFil ) == 1 .and. _aFil[1] == cFilAnt
					// Valida se quantidade do browse de produtos é diferente da quantidade do vetor x filial
					if aColPro[oBrwPro:At()][nPosNec] != _aProdFil[aScan(_aProdFil,{|x| x[nPosPrd] == aColPro[oBrwPro:At()][nPosPrd] .and. x[len(x)] == _aFil[1] })][nPosNec]
						_aProdFil[aScan(_aProdFil,{|x| x[nPosPrd] == aColPro[oBrwPro:At()][nPosPrd] .and. x[len(x)] == _aFil[1] })][nPosNec] := aColPro[oBrwPro:At()][nPosNec]
					endif
				elseif entCent()
					// Entrega centralizada (MV_X_PNC23): a quantidade editada é rateada entre as filiais analisadas, na proporção da
					// demanda de cada uma, mantendo a soma por filial igual ao total da grid
					distNec( idxProd( aColPro[oBrwPro:nAt][nPosPrd] ), aColPro[oBrwPro:At()][nPosNec] )
				endif
				
				aCarCom[ aScan( aCarCom, {|x| AllTrim( x[carPos('C7_PRODUTO')] ) == AllTrim( aColPro[ oBrwPro:nAt ][ nPosPrd ] ) } ) ][ carPos('QUANT') ] := aColPro[oBrwPro:At()][nPosNec]
				aCarCom[ aScan( aCarCom, {|x| AllTrim( x[carPos('C7_PRODUTO')] ) == AllTrim( aColPro[ oBrwPro:nAt ][ nPosPrd ] ) } ) ][ carPos('TOTAL') ] := aColPro[oBrwPro:At()][nPosNec] * aColPro[oBrwPro:nAt][nPosNeg]
				
				if entCent()
					// Entrega centralizada (MV_X_PNC23): a quantidade editada vai inteira para a linha única do produto no carrinho
					cenQtd( aColPro[oBrwPro:nAt][nPosPrd], aColPro[oBrwPro:At()][nPosNec] )
				else
					for nX := 1 to len( _aFil )
						nAux := aScan(_aProdFil,{|x| x[nPosPrd] == aColPro[ oBrwPro:nAt ][ nPosPrd ] .and. x[len(x)] == _aFil[nX] .and. x[nPosFor] == aColPro[ oBrwPro:nAt ][ nPosFor ] .and. x[nPosLoj] == aColPro[ oBrwPro:nAt ][ nPosLoj ] })
						if nAux > 0
							_aProdFil[ nAux ][nPosNec] := aColPro[oBrwPro:At()][nPosNec]
						endif
					next nX

					for nX := 1 to len( _aFil )
						nAux    := aScan( _aProdFil, {|x| x[nPosPrd] == aColPro[ oBrwPro:nAt ][ nPosPrd ] .and. x[len(x)] == _aFil[nX] } )
						nLinCar := aScan( aCarFil, {|x| x[carPos('C7_PRODUTO')] == aColPro[ oBrwPro:nAt ][ nPosPrd ] .and. x[len(x)] == _aFil[nX] } )
						if nAux > 0 .and. nLinCar > 0
							aCarFil[nLinCar][carPos('QUANT')] := _aProdFil[nAux][nPosNec]
							aCarFil[nLinCar][carPos('TOTAL')] := aCarFil[nLinCar][carPos('PRECO')] * _aProdFil[nAux][nPosNec]
							carSeg( nLinCar )
						endif
					next nX
				endif

				// Ajusta também o vetor de backup para que, em caso de restauração, a informação esteja atualizada
				aFullPro[ aScan( aFullPro, {|x| x[nPosPrd] == aColPro[ oBrwPro:nAt ][ nPosPrd ] } ) ] := aClone( aColPro[ oBrwPro:nAt ] )

			else
				// Quando a compra não for multi-filial, foi permitida a edição diretamente no grid principal
				if len( _aFil ) == 1 .and. _aFil[1] == cFilAnt
					if U_JSISPA( aColPro[oBrwPro:At()][nPosPrd] )		// Atualiza o vetor de produtos por filial apenas quando o tipo do produto não for PA
						lSuccess := col2SC2()
					else
						// Valida se quantidade do browse de produtos é diferente da quantidade do vetor x filial
						if aColPro[oBrwPro:At()][nPosNec] != _aProdFil[aScan(_aProdFil,{|x| x[nPosPrd] == aColPro[oBrwPro:At()][nPosPrd] .and. x[len(x)] == _aFil[1] })][nPosNec]
							_aProdFil[aScan(_aProdFil,{|x| x[nPosPrd] == aColPro[oBrwPro:At()][nPosPrd] .and. x[len(x)] == _aFil[1] })][nPosNec] := aColPro[oBrwPro:At()][nPosNec]
						endif
					endif
				elseif entCent()
					// Entrega centralizada (MV_X_PNC23): rateia a quantidade editada entre as filiais analisadas
					if U_JSISPA( aColPro[oBrwPro:At()][nPosPrd] )
						lSuccess := col2SC2()
					endif
					distNec( idxProd( aColPro[oBrwPro:nAt][nPosPrd] ), aColPro[oBrwPro:At()][nPosNec] )
				endif
			EndIf
		ElseIf cField == "PRCNEGOC"					// Alteração no campo do valor negociado
			
			if aScan( aCarCom, {|x| AllTrim( x[carPos('C7_PRODUTO')] ) == AllTrim( aColPro[ oBrwPro:nAt ][ nPosPrd ] ) } ) > 0

				aCarCom[ aScan( aCarCom, {|x| AllTrim( x[carPos('C7_PRODUTO')] ) == AllTrim( aColPro[ oBrwPro:nAt ][ nPosPrd ] ) } ) ][ carPos('PRECO') ] := aColPro[oBrwPro:nAt][nPosNeg]
				aCarCom[ aScan( aCarCom, {|x| AllTrim( x[carPos('C7_PRODUTO')] ) == AllTrim( aColPro[ oBrwPro:nAt ][ nPosPrd ] ) } ) ][ carPos('TOTAL') ] := aColPro[oBrwPro:nAt][nPosNec] * aColPro[oBrwPro:nAt][nPosNeg]

				// Preço em todas as filiais do produto e nas linhas do produto no carrinho, com o total pela quantidade de cada
				// linha (inclusive a linha única da entrega centralizada - MV_X_PNC23)
				aEval( idxProd( aColPro[oBrwPro:nAt][nPosPrd] ), {|x| _aProdFil[x][nPosNeg] := aColPro[oBrwPro:nAt][nPosNeg] } )
				carPrc( aColPro[oBrwPro:nAt][nPosPrd], aColPro[oBrwPro:nAt][nPosNeg] )

			EndIf

		elseif cField == "LEADTIME" 					// Alteração no campo do lead-time do produto
			if aColPro[oBrwPro:At()][nPosLdT] >= 0
				
				nLeadTime := aColPro[oBrwPro:At()][nPosLdT]
				if nLeadTime > 0
					cLeadTime := 'P'
				endif

				DBSelectArea( 'SB1' )
				SB1->( DBSetOrder( 1 ) )		// B1_FILIAL + B1_COD
				if SB1->( DBSeek( FWxFilial( 'SB1' ) + aColPro[ oBrwPro:nAt ][ nPosPrd ] ) )
					RecLock( 'SB1', .F. )
					SB1->B1_PE := nLeadTime
					SB1->( MsUnlock() )
					
					// Se o prazo de entrega do produto for maior do que zero, prioriza a informação do produto
					if nLeadTime == 0
						
						// Posiciona no cadastro do fornecedor padrão para o produto
						DBSelectArea( 'SA2' )
						SA2->( DbSetOrder( 1 ) ) 	// A2_FILIAL + A2_COD + A2_LOJA
						if SA2->( DBSeek( FWxFilial( 'SA2' ) + aColPro[ oBrwPro:nAt ][ nPosFor ] + aColPro[ oBrwPro:nAt ][ nPosLoj ] ) )
							// Verifica se o lead-time do fornecedor é maior do que zero
							if SA2->A2_X_LTIME > 0
								nLeadTime := SA2->A2_X_LTIME
								cLeadTime := 'F'		// Fornecedor
							endif

						endif

						// Se o lead-time ainda estiver sem valor, utiliza o cálculo do prazo médio do fornecedor padrão do produto
						if nLeadTime == 0
							nLeadTime := calcLt( aColPro[ oBrwPro:nAt ][ nPosPrd ], aColPro[ oBrwPro:nAt ][ nPosFor ], aColPro[ oBrwPro:nAt ][ nPosLoj ] )
							cLeadTime := 'C'
						endif

					endif

				endif

				// Estoque de segurança
				// (valor da grid: indicador de produto SBZ ou cadastro geral SB1, conforme U_JSQRYINF)
				nEstSeg := aColPro[ oBrwPro:nAt ][ nPosEMi ]

				// Atualiza os dados da linha do produto conforme alterações realizadas no campo do lead-time
				// Cálculo da duração do estoque com os pedidos de compra aprovados
				nPrjEst := Round( ( aColPro[ oBrwPro:nAt ][ nPosEmE ] - ;
									iif( aConfig[24] == 'S', aColPro[ oBrwPro:nAt ][ nPosVen ], 0 ) + ;
									aColPro[ oBrwPro:nAt ][ nPosQtd ] - ;
									nEstSeg )/ ;
									aColPro[ oBrwPro:nAt ][ nPosCon ], 0 )
				if nPrjEst > 999 
					nPrjEst := 999
				elseif nPrjEst < 0
					nPrjEst := 0
				EndIf
				
				// Cálculo da duração prevista quando as quantidades bloqueadas forem liberadas
				nDurPrv := Round( ( aColPro[ oBrwPro:nAt ][ nPosEmE ] - ;
									aColPro[ oBrwPro:nAt ][ nPosVen ] + ;
									aColPro[ oBrwPro:nAt ][ nPosQtd ] + ;
									aColPro[ oBrwPro:nAt ][ nPosBlq ] - ;
									nEstSeg )/ ;
									aColPro[ oBrwPro:nAt ][ nPosCon ], 0 ) - nLeadTime
				if nDurPrv > 999 
					nDurPrv := 999
				elseif nDurPrv < 0
					nDurPrv := 0
				EndIf
				
				cProduto := aColPro[ oBrwPro:nAt ][ nPosPrd ]

				// Sincroniza o novo lead-time e recalcula a necessidade bruta (sem ajuste de lote, ver
				// fCalNec/lSkipLot) em todas as linhas de _aProdFil deste produto - o lead-time passou a
				// valer para o produto inteiro, nao so para a filial exibida na grid principal
				for nY := 1 to len( _aProdFil )
					if _aProdFil[nY][nPosPrd] == cProduto .and. _aProdFil[nY][nPosOri] != 'E'
						_aProdFil[nY][nPosLdT] := nLeadTime
						_aProdFil[nY][nPosTLT] := cLeadTime
						aInfPrd := { nSpinBx /*nDias*/,;
									 nLeadTime /*nLdTime*/,;
									 _aProdFil[nY][nPosDur],;
									 _aProdFil[nY][nPosCon] /*nConMed*/,;
									 _aProdFil[nY][nPosLtM] /*nLotMin*/,;
									 _aProdFil[nY][nPosQtE] /*nQtdEmb*/,;
									 _aProdFil[nY][nPosLtE] /* nLotEco */,;
									 _aProdFil[nY][nPosEMi] /* nEstSeg */,;
									 _aProdFil[nY][nPosEmE] /* nQtdEst */,;
									 _aProdFil[nY][nPosVen] /* nQtdEmp */,;
									 _aProdFil[nY][nPosQtd] /* nQtdPed */,;
									 _aProdFil[nY][nPosSol] /* nQtdSol */,;
									 _aProdFil[nY][nPosOrd] /* nQtdOrd */ }
						_aProdFil[nY][nPosNec] := fCalNec( aInfPrd, cPerfil, .T. /*lSkipLot*/ )
					endif
				next nY

				// Consolida a necessidade entre as filiais (Individual ou Pool, conforme aConfig[33]) e
				// distribui de volta em _aProdFil - mesma rotina usada por fLoadInf/chgFilter
				nQtdCom := fGrpCalNec( cProduto )
				aColPro[ oBrwPro:nAt ][ nPosNec ] := nQtdCom
				aColPro[ oBrwPro:nAt ][ nPosDur ] := nPrjEst
				aColPro[ oBrwPro:nAt ][ nPosDuP ] := nDurPrv
				aColPro[ oBrwPro:nAt ][ nPosLdT ] := nLeadTime
				aColPro[ oBrwPro:nAt ][ nPosTLT ] := cLeadTime

				// Ajusta tambem o vetor de backup (aFullPro), mesmo padrao ja usado no bloco NECCOMP
				aFullPro[ aScan( aFullPro, {|x| x[nPosPrd] == cProduto } ) ] := aClone( aColPro[ oBrwPro:nAt ] )

			else
				lReturn := .F.
			endif

		EndIf
		
		If cField == "QTDBLOQ"

			// Quando a compra não for multi-filial, foi permitida a edição diretamente no grid principal
			if len( _aFil ) == 1 .and. _aFil[1] == cFilAnt
				// Valida se quantidade do browse de produtos é diferente da quantidade do vetor x filial
				if aColPro[oBrwPro:At()][nPosBlq] != _aProdFil[aScan(_aProdFil,{|x| x[nPosPrd] == aColPro[oBrwPro:At()][nPosPrd] .and. x[len(x)] == _aFil[1] })][nPosBlq]
					_aProdFil[aScan(_aProdFil,{|x| x[nPosPrd] == aColPro[oBrwPro:At()][nPosPrd] .and. x[len(x)] == _aFil[1] })][nPosBlq] := aColPro[oBrwPro:At()][nPosBlq]
				endif
			endif
			
			// Identifica o(s) pedidos pendentes de aprovação para o produto
			cQuery := "SELECT C7.C7_FILIAL, C7.C7_NUM, C7.C7_ITEM FROM "+ RetSqlName( "SC7" ) + " C7 " + CEOL
			cQuery += "WHERE C7.C7_FILIAL "+ U_JSFILIAL( 'SC7', _aFil ) +" "+ CEOL
			cQuery += "  AND C7.C7_PRODUTO = '"+ aColPro[ oBrwPro:nAt ][ nPosPrd ] +"' " + CEOL
			cQuery += "  AND C7.C7_RESIDUO <> 'S' " + CEOL
			cQuery += "  AND C7.C7_ENCER   <> 'E' " + CEOL
			cQuery += "  AND C7.C7_CONAPRO = 'B' " + CEOL
			cQuery += "  AND C7.D_E_L_E_T_ = ' ' " + CEOL
			
			TcQuery cQuery New Alias "APRTMP"
			DBSelectArea( "APRTMP" )
			Count to nQtdSC7
			APRTMP->( DBGoTop() )
			
			if !APRTMP->( EOF() )
				aChvSC7 := {}
				While !APRTMP->( EOF() )
					aAdd( aChvSC7, APRTMP->C7_FILIAL+APRTMP->C7_NUM + APRTMP->C7_ITEM )
					APRTMP->( DBSkip() )
				EndDo
			EndIf
			APRTMP->( DBCloseArea() )
			
			If Len( aChvSC7 ) > 1
				
				aAlt := {"QUANT"}
				
				lReturn := .F.
				aFld := {"C7_NUM","C7_ITEM","C7_PRECO","C7_TOTAL","C7_FORNECE","C7_LOJA","A2_NOME"}
				aHdr := {}
				aAdd( aHdr, { "Quant.", "QUANT", "@E 999,999,999", 11,0,,,"N",,"V",, } )
				aEval( aFld, {|x| aAdd( aHdr, { AllTrim( GetSX3Cache( x, "X3_TITULO" )),;
				                                x,;
				                                GetSX3Cache( x, "X3_PICTURE" ),;
				                                GetSX3Cache( x, "X3_TAMANHO" ),;
				                                GetSX3Cache( x, "X3_DECIMAL" ),;
				                                ,;
				                                GetSX3Cache( x, "X3_USADO"   ),;
				                                GetSX3Cache( x, "X3_TIPO"    ),;
				                                GetSX3Cache( x, "X3_F3"      ),;
				                                GetSX3Cache( x, "X3_CONTEXT" ),;
				                                GetSX3Cache( x, "X3_CBOX"    ),;
				                                GetSX3Cache( x, "X3_RELACAO" )} ) } )
                
                aColPd := {}
                aEval( aChvSC7, {|y| aAdd( aColPd, aClone( { RetField( "SC7", 1, y, "C7_QUANT"   ),;
                                                   SubStr( y, TAMSX3("C7_FILIAL")[1]+1, TAMSX3("C7_NUM")[1] ),;
                                                   SubStr( y, TAMSX3("C7_FILIAL")[1]+TAMSX3("C7_NUM")[1]+1, TAMSX3("C7_ITEM")[1] ),;
                                                   RetField( "SC7", 1, y, "C7_PRECO"   ),;
                                                   RetField( "SC7", 1, y, "C7_TOTAL"   ),;
                                                   RetField( "SC7", 1, y, "C7_FORNECE" ),;
                                                   RetField( "SC7", 1, y, "C7_LOJA"    ),;
                                                   RetField( "SA2", 1, xFilial( "SA2" ) +; 
                                                                       RetField( "SC7", 1, y, "C7_FORNECE" ) +; 
                                                                       RetField( "SC7", 1, y, "C7_LOJA"    ), "A2_NOME" ),;
                                                   .F. /*lDeleted*/ } ) ) } )
				
				cStlBtn := "QPushButton { "
				cStlBtn += " margin: 2px; "
			    cStlBtn += " border-style: outset;"
			    cStlBtn += " border-width: 2px;"
			    cStlBtn += " border: 1px solid #C0C0C0;"
			    cStlBtn += " border-radius: 5px;"
			    cStlBtn += " border-color: #C0C0C0;"
			    cStlBtn += " font: bold 12px Arial;"
			    cStlBtn += " padding: 6px;"
			    cStlBtn += "}"
			    cStlBtn += "QPushButton:pressed {"
			    cStlBtn += " background-color: #e6e6f9;"
			    cStlBtn += " border-style: inset;"
			    cStlBtn += "}"
			    
			    cStlSai := "QPushButton { "
				cStlSai += " margin: 2px; "
			    cStlSai += " border-style: outset;"
			    cStlSai += " border-width: 2px;"
			    cStlSai += " border: 1px solid #C0C0C0;"
			    cStlSai += " border-radius: 5px;"
			    cStlSai += " border-color: #C0C0C0;"
			    cStlSai += " font: bold 12px Arial;"
			    cStlSai += " padding: 6px;"
			    cStlSai += "}"
			    cStlSai += "QPushButton:pressed {"
			    cStlSai += " background-color: #e6e6f9;"
			    cStlSai += " border-style: inset;"
			    cStlSai += "}"
			    
				// Exibe tela para que o comprador possa selecionar em qual dos pedidos ele gostaria de alterar a quantidade
				DEFINE MSDIALOG oDlgOpc TITLE "Defina as quantidades corretas dos pedidos abaixo" FROM 000, 000 TO 200, 500 COLORS 0, 16777215 PIXEL
			    oPedidos := MsNewGetDados():New( 002, 002, 078, 250, GD_UPDATE, "AllwaysTrue", "AllwaysTrue", "", aAlt,, Len(aColPd), "AllwaysTrue", "", "AllwaysTrue", oDlgOpc, aHdr, aColPd)
			    @ 158, 416 BTNBMP oBtnSel RESNAME "ok.png" SIZE 040, 040 OF oDlgOpc ACTION  { lReturn := fVldGrid( oPedidos, M->QTDBLOQ ),;
                                                                                               oNewGrid := oPedidos,; 
                                                                                               iif( fVldGrid( oPedidos, M->QTDBLOQ ), oDlgOpc:End(), MsgStop( "Os campos de quantidade do grid não estão preenchidos adequadamente!","Campos de quantidade..." ) ) } WHEN .T. PIXEL
			                          
			    @ 158, 460 BTNBMP oBtnFec RESNAME "final.png" SIZE 040, 040 OF oDlgOpc ACTION { lReturn := .F., oDlgOpc:End() } WHEN .T. PIXEL
			    oBtnFec:SetCss( cStlSai )
			    ACTIVATE MSDIALOG oDlgOpc CENTERED
			    
			    // Verifica se pressionou o botão Ok
			    if lReturn
			    	
			    	nPosNum := aScan( oNewGrid:aHeader,{|x| AllTrim( x[2] ) == "C7_NUM"   } )
			    	nPosIte := aScan( oNewGrid:aHeader,{|x| AllTrim( x[2] ) == "C7_ITEM"  } ) 
			    	
			    	For nX := 1 to Len( oNewGrid:aCols )
			    		
				    	DBSelectArea( "SC7" )
						SC7->( DBSetOrder( 1 ) )
						If DbSeek( xFilial( "SC7" ) + oNewGrid:aCols[nX][nPosNum] + oNewGrid:aCols[nX][nPosIte] )
							
							aIte := {}
							aCab := {}
							aAdd( aCab, { "C7_FILIAL" , xFilial( "SC7" ) } )
							aAdd( aCab, { "C7_NUM"    , oNewGrid:aCols[nX][nPosNum] } )
							aadd( aCab, {"C7_EMISSAO" , SC7->C7_EMISSAO })
							aadd( aCab, {"C7_FORNECE" , SC7->C7_FORNECE })
							aadd( aCab, {"C7_LOJA"    , SC7->C7_LOJA })
							aadd( aCab, {"C7_COND"    , SC7->C7_COND })
							aadd( aCab, {"C7_CONTATO" , SC7->C7_CONTATO })
							aadd( aCab, {"C7_FILENT"  , cFilAnt })
							
							aLin := {}
							If oNewGrid:aCols[nX][carPos('QUANT')] > 0 
								
								// Verifica se a quantidade no grid para o item do pedido é diferente da quantidade atual do item no pedido
								if oNewGrid:aCols[nX][carPos('QUANT')] != SC7->C7_QUANT
								
									aAdd( aLin, { "C7_ITEM"    , oNewGrid:aCols[nX][nPosIte], Nil } )
									aAdd( aLin, { "C7_PRODUTO" , SC7->C7_PRODUTO, Nil } )
									aAdd( aLin, { "C7_QUANT"   , oNewGrid:aCols[nX][carPos('QUANT')], Nil } )
									aAdd( aLin, { "C7_PRECO"   , SC7->C7_PRECO, Nil } )
									aAdd( aLin, { "C7_TOTAL"   , SC7->C7_PRECO * oNewGrid:aCols[nX][carPos('QUANT')], Nil } ) 
									aAdd( aLin, { "C7_CONAPRO" , SC7->C7_CONAPRO, Nil } )
									aAdd( aLin, { "C7_REC_WT"  , SC7->(Recno()), Nil } )
								Else
									Loop
								EndIf
							Else
								
								aAdd( aLin, { "C7_ITEM"   , oNewGrid:aCols[nX][nPosIte], Nil } )
								aAdd( aLin, { "C7_PRODUTO", SC7->C7_PRODUTO, Nil } )
								aAdd( aLin, { "AUTDELETA" , "S", Nil } )
								aAdd( aLin, { "C7_REC_WT" , SC7->(Recno()), Nil } )
								
							EndIf
							aAdd( aIte, aClone( aLin ) )
							
							lMsErroAuto := .F.
							Processa({|| MATA120( 1, aCab, aIte, 4/*nOpc*/, .F./*lShowDlg*/ ) }, "Alterando pedido "+ oNewGrid:aCols[nX][nPosNum] +;
							                      ", item "+ oNewGrid:aCols[nX][nPosIte] +"...","Aguarde enquanto processo as alterações no pedido...")
							
							if lMsErroAuto 
								MostraErro()
								lReturn := .F.
							Else
								MsgInfo( "O item <b>"+ oNewGrid:aCols[nX][nPosIte] +"</b> do pedido "+; 
								         oNewGrid:aCols[nX][nPosNum] +" foi alterado, pressione <b>F5</b> quando quiser atualizar "+;
								         "as informações do grid!","Pronto!" )
							EndIf
							
						EndIf
			    		
			    	Next nX
			    	
			    EndIf
				
			ElseIf Len( aChvSC7 ) == 1
				
				DBSelectArea( "SC7" )
				SC7->( DBSetOrder( 1 ) )
				If DbSeek( aChvSC7[1] )
					
					aIte := {}
					aCab := {}
					aAdd( aCab, { "C7_FILIAL"  , SubStr( aChvSC7[1], 01, TAMSX3('C7_FILIAL')[1] ) } )
					aAdd( aCab, { "C7_NUM"     , SubStr( aChvSC7[1], TAMSX3('C7_FILIAL')[1]+1, TAMSX3("C7_NUM")[1] ) } )
					aadd( aCab, { "C7_EMISSAO" , SC7->C7_EMISSAO })
					aadd( aCab, { "C7_FORNECE" , SC7->C7_FORNECE })
					aadd( aCab, { "C7_LOJA"    , SC7->C7_LOJA })
					aadd( aCab, { "C7_COND"    , SC7->C7_COND })
					aadd( aCab, { "C7_CONTATO" , SC7->C7_CONTATO })
					aadd( aCab, { "C7_FILENT"  , SubStr( aChvSC7[1], 01, TAMSX3('C7_FILENT')[1] ) } )
					
					aLin := {}
					If aColPro[oBrwPro:At()][nPosBlq] > 0
						
						aAdd( aLin, { "C7_ITEM"   , SubStr( aChvSC7[1], TAMSX3('C7_FILIAL')[1]+TAMSX3("C7_NUM")[1]+1, TAMSX3("C7_ITEM")[1] ), Nil } )
						aAdd( aLin, { "C7_PRODUTO", SC7->C7_PRODUTO, Nil } )
						aAdd( aLin, { "C7_QUANT"  , aColPro[oBrwPro:At()][nPosBlq], Nil } )
						aAdd( aLin, { "C7_PRECO"  , SC7->C7_PRECO, Nil } )
						aAdd( aLin, { "C7_TOTAL"  , SC7->C7_PRECO * aColPro[oBrwPro:At()][nPosBlq], Nil } )
						aAdd( aLin, { "C7_CONAPRO", SC7->C7_CONAPRO, Nil } )
						aAdd( aLin, { "C7_REC_WT" , SC7->(Recno()), Nil } )
						
					Else
						
						aAdd( aLin, { "C7_ITEM"   , SubStr( aChvSC7[1], TAMSX3('C7_FILIAL')[1]+TAMSX3("C7_NUM")[1]+1, TAMSX3("C7_ITEM")[1] ), Nil } )
						aAdd( aLin, { "C7_PRODUTO", SC7->C7_PRODUTO, Nil } )
						aAdd( aLin, { "AUTDELETA" , "S", Nil } )
						aAdd( aLin, { "C7_REC_WT" , SC7->(Recno()), Nil } )
						
					EndIf
					aAdd( aIte, aClone( aLin ) )
					
					lMsErroAuto := .F.
					Processa({|| MATA120( 1, aCab, aIte, 4/*nOpc*/, .F./*lShowDlg*/ ) }, "Alterando pedido "+ SubStr( aChvSC7[1], 1, TAMSX3("C7_NUM")[1] ) +", item "+ SubStr( aChvSC7[1], TAMSX3("C7_NUM")[1]+1, TAMSX3("C7_ITEM")[1] ) +"...","Aguarde enquanto processo as alterações no pedido...")
					
					if lMsErroAuto 
						MostraErro()
						lReturn := .F.
					Else
						MsgInfo( "O item "+ SubStr( aChvSC7[1], TAMSX3('C7_FILIAL')[1]+TAMSX3("C7_NUM")[1]+1, TAMSX3("C7_ITEM")[1] ) +" do pedido "+; 
						         SubStr( aChvSC7[1], TAMSX3('C7_FILIAL')[1]+1, TAMSX3("C7_NUM")[1] ) +" foi alterado, pressione <b>F5</b> quando quiser atualizar "+;
						         "as informações do grid!","Pronto!" )
					EndIf
					
				EndIf

			Else
				Hlp( 'NOPEDPEND',;
					 'Não foram encontrados pedidos pendentes referente a este produto com seu respectivo fornecedor',;
					 'A edição pode ser realizada apenas quando há pedidos com saldo pendente de aprovação' )
				// Restaura quantidade anterior à edição do campo
				aColPro[oBrwPro:nAt][nPosBlq] := _nQtBlq
				lReturn := .T.
			EndIf

		EndIf
		
	EndIf

	if lReturn
		aFullPro[ aScan( aFullPro, {|x| x[nPosPrd] == aColPro[oBrwPro:nAt][nPosPrd] } ) ] := aClone( aColPro[oBrwPro:nAt] )
	endif

	SetKey( VK_F5, {|| Processa( {|lEnd| fLoadInf(,,@lEnd) }, 'Aguarde!','Analisando dados do MRP...', .T. ) } )
	SetKey( VK_F12, {|| fManPar() } )
	SetKey( VK_F7, {|| rotProd() } )
	
Return ( lReturn )

/*/{Protheus.doc} col2SC2
Função para atualizar dados do produto cuja alteração ocorreu na grid principal para a tabela temporária de PAs
@type function
@version 12.1.2510
@author Jean Carlos Pandolfo Saggin
@since 15/05/2026
@return logical, lSuccess
/*/
static function col2SC2()
	
	local lSuccess := .T. as logical
	local cReadVar := ReadVar()

	if aColPro[oBrwPro:nAt][nPosChk]
		DBSelectArea( 'TMPSC2' )
		TMPSC2->( DBSetOrder( 1 ) )
		lSuccess := TMPSC2->( DBSeek( aColPro[oBrwPro:nAt][nPosPrd] ) )
		if lSuccess
			RecLock( 'TMPSC2', .F. )
			TMPSC2->C2_QUANT := iif("NECCOMP" $ cReadVar, &(cReadVar), aColPro[oBrwPro:nAt][nPosNec])
			TMPSC2->( MsUnlock() )
		endif
	endif

return lSuccess

/*
+-----------------+-------------------------+---------------------------------+-------------------+
| Fonte: GMPAICOM | Funcao:  fVldGrid       | Autor: Jean Carlos P. Saggin    |  Data: 19.11.2019 |
+-----------------+-------------------------+---------------------------------+-------------------+
| Descricao: Função para validar as informações digitadas no grid                                 |
+-------------------------------------------------------------------------------------------------+
| Parametros recebidos:                                                                           |
| oGrid: Grid com os dados alterados                                                              |
| nNewQtd: Quantidade informada no grid principal do peinel de compras                            |
+-------------------------------------------------------------------------------------------------+
| Retorno da funcao: lRet (retorno .T.=Continua ou .F.=Bloqueia)                                  |
+-------------------------------------------------------------------------------------------------+  
*/
Static Function fVldGrid( oGrid, nNewQtd )
	
	Local lRet := .T.
	Local nSum := 0
	
	aEval( oGrid:aCols, {|x| nSum += x[ aScan( oGrid:aHeader, {|x| AllTrim( x[2] ) == "QUANT" } ) ] } )
	lRet := ( nSum == nNewQtd )
	
	If lRet
		aEval( oGrid:aCols, { |x| iif( x[ aScan( oGrid:aHeader, {|x| AllTrim( x[2] ) == "QUANT" } ) ] < 0, lRet := .F., lRet := lRet ) } )
	EndIf
	
Return ( lRet )

/*
+-----------------+-------------------------+---------------------------------+-------------------+
| Fonte: GMPAICOM | Funcao:  fManPar        | Autor: Jean Carlos P. Saggin    |  Data: 18.07.2019 |
+-----------------+-------------------------+---------------------------------+-------------------+
| Descricao: Função para manutenção dos parâmetros internos da rotina.                            |
+-------------------------------------------------------------------------------------------------+
| Parametros recebidos: nenhum                                                                    |
+-------------------------------------------------------------------------------------------------+
| Retorno da funcao: Nil                                                                          |
+-------------------------------------------------------------------------------------------------+  
*/
Static Function fManPar()

	Local aArea    := GetArea()
	Local cAliCfg  := AllTrim( SuperGetMv( 'MV_X_PNC03',,"999" ) )
	local cDictVer := AllTrim( SuperGetMv( 'MV_X_PNC20',,"00" ) )
	local cTblCfg  := "PNC_CONFIG_"+ cEmpAnt

	Private cCadastro := ""

	// Quando a tabela própria de configurações (fora do dicionário de dados do Protheus) está
	// disponível, a manutenção passa a ser feita diretamente nela, sem depender do dicionário (SXn)
	if ! Empty( cDictVer ) .and. cDictVer > "00" .and. TCCanOpen( cTblCfg )

		cCadastro := "Alteração de configurações internas"
		if U_JSMANPAR( 4 /* nOpc - Alterar */ )
			aConfig := U_JSGETCFG( .F. /*lAuto*/ )
			Processa( {|lEnd| fLoadInf(,,@lEnd) }, 'Aguarde!','Analisando dados do MRP...', .T. )
		endif

		RestArea( aArea )
		Return ( Nil )
	endif

	// Fluxo legado (dicionário de dados do Protheus) - mantido para ambientes ainda não migrados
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
	If ( cAliCfg )->( DbSeek( xFilial( cAliCfg ) + cEmpAnt + cFilAnt ) )

		cCadastro := "Alteração de configurações internas"
		If AxAltera( cAliCfg, ( cAliCfg )->( Recno() ), 4 ) == 1
			aConfig := U_JSGETCFG(.F. /*lAuto*/ )
			Processa( {|lEnd| fLoadInf(,,@lEnd) }, 'Aguarde!','Analisando dados do MRP...', .T. )
		EndIf

	EndIf

	RestArea( aArea )
Return ( Nil )

/*/{Protheus.doc} GMINDPRO
Função para recalcular os índices do produtos para a rotina do painel de compras
@type function
@version 12.1.25
@author Jean Carlos Pandolfo Saggin
@since 22/07/2019
@param aParam, array, Parâmetros recebidos para execução da rotina via schedule
/*/
User Function GMINDPRO( aParam )
	
	Local cQuery    := ""
	Local nIndGir   := 0
	local nQtdProd  := 0 as numeric
	local nQtdDoc   := 0 as numeric
	Local nConMed   := 0
	Local lEvento   := .F.
	Local cMsg      := ""
	Local nPrjEst   := 0
	local dPrjAux   := StoD(" ")
	local lWF       := .F. as logical
	Local nQtdCom   := 0
	Local nQtd      := 0
	Local nAtu      := 0
	Local aInfPrd   := {}
	Local aPerAna   := {}
	Local nDUteis   := 0
	// Local lFunIna   := .F.
	local nLeadTime := 0  as numeric
	local cLeadTime := "" as character
 	local lMVPNC12  := .F. as logical
	local aAuxWF    := {} as array
	local oProcess  as object
	local oHTML     as object
	local cDtTime   as character
	local lManual   := .F. as logical
	local cFornece  := "" as character
	local cLoja     := "" as character
	Local aAux      := {} as array
	local nVenda    := 0 as numeric
	local nConsumo  := 0 as numeric
	local lInclui   := .F. as logical
	local aPerProd  := {} as array 
	local dDataAux  as date
	local nDiasAux  := 0 as numeric
	local nDiasTot  := 0 as numeric
	local nTempo    := 0 as numeric
	local nX        := 0 as numeric
	local aDataWF   := {} as array
	local nLin      := 0 as numeric
	local cColor    := "" as character
	local nQtdAtual := 0 as numeric
	local lPEPNC04  := ExistBlock( "PEPNC04" )
	local nEstoque  := 0 as numeric
	local dHoje     := Date() as date
	local lPEPNC08  := ExistBlock( 'PEPNC08' )
	local xPEPNC08  := Nil
	local lTrfFil   := .F. as logical
	local lAnaRev   := .F. as logical
	local oSnap     := Nil
	local nDiasAna  := 0 as numeric
	local nCM12M    := 0 as numeric
	local nCM06M    := 0 as numeric
	local nCM03M    := 0 as numeric
	local nCMAnt    := 0 as numeric
	local lZB3Own   := .F. as logical
	local aProdLot  := {} as array			// Fase 3: produtos classificados no caminho em lote (agregacoes via GROUP BY)
	local aProdLeg  := {} as array			// Fase 3: produtos classificados no caminho legado (B1_CODANT ou inclusao recente)
	local aProdFor  := {} as array			// Fase 3: subconjunto de aProdLot elegivel a resolucao de fornecedor/preco em lote
	local hIsLote   := Nil					// Fase 3: hash cProduto -> .T. para checagem O(1) dentro do laco principal
	local hQtdSai   := Nil					// Fase 3: hash de saida de fMonLotSD - contagem de saidas SD2 por produto
	local hQtdOp    := Nil					// Fase 3: hash de saida de fMonLotSD - contagem de OPs/consumo SD3 por produto
	local hVenda    := Nil					// Fase 3: hash de saida de fMonLotSD - soma de venda SD2 por produto
	local hConsum   := Nil					// Fase 3: hash de saida de fMonLotSD - soma de consumo SD3 por produto
	local hPedido   := Nil					// Fase 3: hash de saida de fMonLotSD - pedidos distintos SD2 por produto
	local hOps      := Nil					// Fase 3: hash de saida de fMonLotSD - OPs distintas SD3 por produto
	local hFornLt   := Nil					// Fase 3: hash cProduto -> candidatos de fornecedor/prazo/preco (fMonLotFor/Prc/Fb)
	local nDUteisLt := 0 as numeric			// Fase 3: dias uteis/corridos do periodo padrao, calculado 1x para todo o caminho em lote
	local nTamA2Cd  := 0 as numeric			// Fase 1 (item 4): tamanho de A2_COD, hoisted para fora do laco principal
	local nTamA2Lj  := 0 as numeric			// Fase 1 (item 4): tamanho de A2_LOJA, hoisted para fora do laco principal
	local lIsLote   := .F. as logical		// Fase 3: indica se o produto da iteracao atual esta no caminho em lote
	local aFornCand := {} as array			// Fase 3: candidatos de fornecedor do produto atual, lidos de hFornLt
	local nAuxHM    := 0 as numeric			// Auxiliar generico para o padrao HMGet( hash, chave, @saida )
	local xGpTpAux  := Nil					// Auxiliar para eliminar IIF() na montagem de _aFilters (CLAUDE.md - IIF proibido)
	local cAvisoAux := "" as character		// Auxiliar para eliminar IIF() na gravacao do campo AVISO
	local cJustAux  := "" as character		// Auxiliar para eliminar IIF() na gravacao do campo JUSTIF
	local cTpDiaAux := "" as character		// Auxiliar para eliminar IIF() na montagem de aDataWF
	local nRoundAux := 0 as numeric			// Auxiliar para eliminar IIF() encadeado na montagem da mensagem de atraso
	local cSufAux   := "" as character		// Auxiliar para eliminar IIF() encadeado na montagem da mensagem de atraso
	local dDtIni    := StoD("") as date		// Contagem de tempo: data/hora de inicio do processamento
	local dDtFim    := StoD("") as date		// Contagem de tempo: data/hora de termino do processamento
	local nSegIni   := 0 as numeric			// Contagem de tempo: segundos desde a meia-noite no inicio
	local nSegFim   := 0 as numeric			// Contagem de tempo: segundos desde a meia-noite no termino
	local nTotalSeg := 0 as numeric			// Contagem de tempo: total de segundos decorridos (trata virada de dia)
	local nHoras    := 0 as numeric			// Contagem de tempo: horas do tempo total decorrido
	local nMinutos  := 0 as numeric			// Contagem de tempo: minutos do tempo total decorrido
	local nSegRest  := 0 as numeric			// Contagem de tempo: segundos restantes do tempo total decorrido
	local cTmpProc  := "" as character		// Contagem de tempo: tempo total formatado (hh:mm:ss)

	Private cPerfDef := "" as character
	Private cPerfil  := "" as character
	Private cFdGroup := "" as character
	Private _aFil    := {} as array
	Private cZB6     := "" as character
	Private aConfig  := {} as array
	Private cZB3     := "" as character
	Private _aFilters := {}
	Private _cPedSol := "" as character
	Private cDictVer := "00" as character
	Private cFornSM0 := "" as character

	Default aParam := {}

	// Contagem de tempo de processamento (inicio) - exibida ao final da rotina via ConOut
	dDtIni  := Date()
	nSegIni := Seconds()
	hFormula := HMNew()					// Fase 1 (item 2): cache novo a cada execucao (evita cache indevido entre filiais)
	
	// Valida parâmetros
	if aParam != Nil .and. Len( aParam ) > 0
		
		ConOut( FunName() + ' - ' + DtoC( dHoje ) + ' - ' + Time() + ' - ' + 'CONECTANDO NA EMPRESA EMPRESA '+ aParam[01] +' E FILIAL '+ aParam[02] +'!' )
		RpcClearEnv()
		RpcSetType( 3 )
		PREPARE ENVIRONMENT EMPRESA aParam[01] FILIAL aParam[02] TABLES "SB1,SD1,SA2" MODULO "CFG" 

		// Valida existência dos parâmetros do painel de compras antes de executar a rotina
		cDictVer := Alltrim(SuperGetMv( 'MV_X_PNC20',,"00" ))
		aConfig := U_JSGETCFG( .T. /*lAuto*/ )
		if Len( aConfig ) == 0
			ConOut( FunName() + ' - ' + DtoC( dHoje ) + ' - ' + Time() + ' - ' + 'PARAMETROS DO PAINEL DE COMPRAS NAO CADASTRADOS PARA A EMPRESA '+ cEmpAnt +' E FILIAL '+ cFilAnt +'!' )
			RESET ENVIRONMENT
			Return ( Nil )
		EndIf

	else
		lManual := .T.
		// Valida existência dos parâmetros do painel de compras antes de executar a rotina
		aConfig := U_JSGETCFG( .F. /*lAuto*/ )
		if Len( aConfig ) == 0
			hlp( 'SEMPARAMETROS',;
				 'Não foram encontrados parâmetros para o painel de compras',;
				 'Realize as configurações necessárias antes de prosseguir' )
			Return ( Nil )
		EndIf
	EndIf

	// Atualiza apenas na primeira vez
	if Empty( _cPedSol )
		_cPedSol := aConfig[27]			// Tipo de documento a ser gerado no fechamento do carrinho 1-Pedido 2-Solicitação ou 3-Usuário Escolhe
	endif

	// Filiais
	_aFil := { cFilAnt }
	lTrfFil := U_JSTRFFIL( cFilAnt )			// Indica se a filial considera movimentações intra-grupo no cálculo de média de consumo
	lAnaRev := U_JSANAREV( cFilAnt )			// Indica se a filial deriva a sugestão de compra dos componentes a partir das estruturas (análise reversa)
	if lAnaRev
		oSnap := HMNew()						// Snapshot de dados por produto para a fase de análise reversa (U_JSREVEST)
	endif

	// Fornecedores que sejam empresas do mesmo grupo econômico (usado por betterSupplier/qryAvgLt
	// para desconsiderá-los como fornecedor válido) - calculado uma única vez, fora do while abaixo
	cFornSM0 := montaSM0()

	cZB6 := AllTrim( SuperGetMv( 'MV_X_PNC04',,"" ) )			// Alias da tabela ZB6 no ambiente do cliente
	cZB3 := "PNC_PROD_"+ cEmpAnt							// Nome fixo da tabela de índices por produto (fora do dicionário)
	cFdGroup  := AllTrim( Upper( SuperGetMv( 'MV_X_PNC13',,'B1_GRUPO' ) ) )

	// Hoist de tamanhos de campo (TAMSX3) usados repetidamente dentro do laco principal de produtos -
	// calculados uma unica vez aqui, pois nao mudam durante a execucao da rotina (Fase 1, item 4)
	nTamA2Cd := TAMSX3('A2_COD')[1]
	nTamA2Lj := TAMSX3('A2_LOJA')[1]

	// Auxiliar para eliminar IIF() na montagem de _aFilters (CLAUDE.md - IIF() proibido)
	if SB1->( FieldPos( 'B1_XGPTP' ) ) > 0
		xGpTpAux := Space(TAMSX3('B1_XGPTP')[1] )
	else
		xGpTpAux := Nil
	endif

	_aFilters := { Space(200),;
					Space(200),; 
					Space(nTamA2Cd),;
					Space(TAMSX3(cFdGroup)[1] ),;
					Space(TAMSX3('B1_COD')[1] ),;
					Space( nTamA2Lj ),;
					xGpTpAux,;
					.F. /* lCancel */ }

	_aFilters[2] := PADR(aConfig[21],200,' ')					// pré-definições dos tipos de produtos a serem analisados
	
	// Perfis de cálculo (tabela interna PNC_PERFIL_<empresa>): migração do cadastro antigo e perfil padrão
	if ! U_JSPFLCHK( .T. /* lAuto */ )
		FWLogMsg( 'WARN', /*cTransactionId*/, 'SMARTSUPPLY', 'GMINDPRO', '', '01', 'GMINDPRO - '+ Time() +' - Perfis de cálculo indisponíveis: recálculo não executado' )
		Return Nil
	endif

	// Define um perfil de cálculo padrão
	cPerfDef     := U_JSPFLDEF()
	cPerfil      := cPerfDef

	// Valida se existe o parâmetro configurado no ambiente
	lMVPNC12 := GetMv( 'MV_X_PNC12', .T. /* lCheck */ )
	cDtTime := FWTimeStamp(2)
	
	// Valida existência da função que analisa produtos pendentes de inativação
	// lFunIna := ExistBlock( "GMPRDDES" )
	// IF lFunIna
	// 	ExecBlock( "GMPRDDES", .F., .F., Nil )
	// EndIf

	// Realiza chamada da rotina que analisa pedidos de compras com quantidade a classificar e sem pré-nota de entrada
	if ExistBlock( 'GMPCACLA' )
		ExecBlock( 'GMPCACLA', .T., .T., Nil )
	endif
	
	aPerAna := U_JSPERANA( aConfig, dHoje )
	
	if lManual	
		_aFilters := prodFilter( _aFilters, lManual )
	endif

	// Obtem os dados dos produtos do MRP
	cQuery := U_JSQRYINF( aConfig, _aFilters )
	DBUseArea( .T., 'TOPCONN', TcGenQry(,,cQuery), 'PRDTMP', .F., .T. )
	
	Count to nQtd
	
	if lManual
		ProcRegua( nQtd )
	endif
	PRDTMP->( DbGoTop() )
	
	If !PRDTMP->( EOF() )
		
		DbSelectArea( 'SB1' )

	    // Abre e indexa a tabela de índices por produto via helper compartilhado (openZB3) - idempotente,
	    // então se a rotina principal do painel (GMPAICOM) já deixou a área aberta para a sessão, este
	    // trecho não reabre; lZB3Own marca se foi ESTA chamada quem abriu, para saber se deve fechar
	    // ao final (nunca fechar uma área que outra chamada ainda precisa - ver GMPAICOM.prw)
	    lZB3Own := Select( cZB3 ) == 0
	    if ! openZB3()
	        Hlp( 'PNC_PROD',;
	             'Tabela de índices por produto ('+ cZB3 +') ainda não foi criada ou está desatualizada!',;
	             'Acesse o assistente de configuração (Alt+F11), avance até a etapa Dicionário de Dados e conclua para criar/atualizar a estrutura' )
	        PRDTMP->( DBCloseArea() )
	        Return Nil
	    endif
	    
		DBSelectArea( 'SA2' )
		SA2->( DBSetOrder( 1 ) )	

		// Fase 3 (performance): classifica os produtos entre o caminho em lote (agregacoes calculadas
		// em bloco, via GROUP BY) e o caminho legado (mantido identico ao original, produto a produto -
		// B1_CODANT preenchido ou inclusao recente). Ver plano de performance de GMINDPRO.
		aProdLot := {}
		aProdLeg := {}
		hIsLote  := HMNew()
		fSepLote( aPerAna, aProdLot, aProdLeg, hIsLote )

		hQtdSai  := HMNew()
		hQtdOp   := HMNew()
		hVenda   := HMNew()
		hConsum  := HMNew()
		hPedido  := HMNew()
		hOps     := HMNew()
		hFornLt  := HMNew()

		if Len( aProdLot ) > 0

			fMonLotSD( aProdLot, aPerAna, lTrfFil, lPEPNC08, hQtdSai, hQtdOp, hVenda, hConsum, hPedido, hOps )

			// Fornecedor/preco em lote: so se aplica quando o produto nao e PA e o modo de selecao de
			// fornecedor nao e "Fabricante" (aConfig[22] == '1' resolve direto por produto, sem custo de
			// query, dentro do laco principal - ver GMINDPRO)
			if aConfig[22] != '1'

				aProdFor := {}
				for nX := 1 to Len( aProdLot )
					if ! U_JSISPA( aProdLot[nX] )
						aAdd( aProdFor, aProdLot[nX] )
					endif
				next nX

				if Len( aProdFor ) > 0
					fMonLotFor( aProdFor, cFornSM0, hFornLt )
					fMonLotPrc( aProdFor, hFornLt )
					fMonLotFb( aProdFor, hFornLt, aConfig[32], _aFil )
				endif

			endif

		endif

		nDUteisLt := countDays( aPerAna[01], aPerAna[02] )


    	While !PRDTMP->( EOF() )
    		
    		nAtu++
    		ConOut( FunName() + ' - ' + DtoC( dHoje ) + ' - ' + Time() + ' - ' + 'ANALISANDO PRODUTO '+ AllTrim( SubStr( PRDTMP->B1_DESC, 01, 30 ) ) +' ( '+ AllTrim( PRDTMP->B1_COD ) +' )' )
			if lManual
				IncProc( 'Analisando produto '+ AllTrim( PRDTMP->B1_DESC ) +'... [ '+ cValToChar( Round((nAtu/nQtd)*100,0)) +'% ]' )
			endif
			
			// Posiciona no registro físico do produto
    		SB1->( DbGoTo( PRDTMP->RECSB1 ) )

			dDatInc  := getDatInc( aPerAna[01] /* dIni */ )
			aPerProd := {} 						// Vetor de períodos a serem considerados para cada produto
			dDataAux := aPerAna[02]				// Variável auxiliar para ajudar a determinar a faixa de período de cada produto
			nDiasAux := 0						// Variável auxiliar para contagem de dias já analisados
			nDiasTot := aPerAna[02]-(aPerAna[01]-1)	// Total de dias que vão ser analisados para o produto
			
			// Valida existência de codigo de produto anterior 
			if Empty( SB1->B1_CODANT )
				aAdd( aPerProd, { SB1->B1_COD, dDatInc, aPerAna[02], 1 } )
			else
				while dDataAux > aPerAna[01]
					nDiasAux := dDataAux - dDatInc
					dDataAux := dDataAux - nDiasAux
					aAdd( aPerProd, { SB1->B1_COD, dDataAux, dDataAux + nDiasAux, nDiasAux/nDiasTot } )		
					if dDataAux > aPerAna[01] .and. !Empty( SB1->B1_CODANT )
						SB1->( DBSeek( FWxFilial( 'SB1' ) + SB1->B1_CODANT ) )
						dDatInc := getDatInc( aPerAna[01] )
					else
						Exit
					endif
				end
				nTempo :=  aPerProd[1][3] - aPerProd[len(aPerProd)][2]
				if nTempo < nDiasTot
					for nX := 1 to len( aPerProd )
						aPerProd[nX][4] := ( aPerProd[nX][3] - aPerProd[nX][2] ) / nTempo
					next nX
				endif
				
			endif

			// aPerProd
			// aPerProd[n][1]: Codigo do produto
			// aPerProd[n][2]: Inicio do período de análise do produto
			// aPerProd[n][3]: Fim do período de análise do produto
			// aPerProd[n][4]: Percentual correspondente a quantidade de dias em que o produto foi analisado 

			// Re-posiciona no registro físico do produto
    		SB1->( DbGoTo( PRDTMP->RECSB1 ) )

			lPA := U_JSISPA( PRDTMP->B1_COD )
			lIsLote := .F.
			HMGet( hIsLote, PRDTMP->B1_COD, @lIsLote )
			if ! lPA
				if lIsLote .and. aConfig[22] != '1'
					// Caminho em lote (Fase 3): candidatos ja resolvidos em hFornLt (fornecedor/prazo/preco)
					aFornCand := {}
					HMGet( hFornLt, PRDTMP->B1_COD, @aFornCand )
					if ValType( aFornCand ) == 'A' .and. Len( aFornCand ) > 0
						aAux := fMelhorFor( aFornCand, aConfig )
						cFornece := PADR( aAux[1], nTamA2Cd, ' ' )
						cLoja    := PADR( aAux[2], nTamA2Lj, ' ' )
					else
						cFornece := Space( nTamA2Cd )
						cLoja    := Space( nTamA2Lj )
					endif
				else
					// Caminho legado (inclui modo "Fabricante", resolvido direto por betterSupplier sem custo de query)
					aAux := {}
					aAux := betterSupplier( PRDTMP->B1_COD,; 
											aConfig,;
											Space( nTamA2Cd ),;
											Space( nTamA2Lj ) )
					cFornece := PADR( aAux[1], nTamA2Cd, ' ' )		// Codigo do fornecedor
					cLoja    := PADR( aAux[2], nTamA2Lj, ' ' )		// Codigo da loja
				endif
			else
				cFornece := Space( nTamA2Cd )
				cLoja    := Space( nTamA2Lj )
			endif
			
			// Identifica lead-time conforme regra definida para produto, fornecedor (informado) ou fornecedor (calculado)
			if PRDTMP->B1_PE > 0
				nLeadTime := PRDTMP->B1_PE
				cLeadTime := 'P'		// Produto
			elseif lPA
				nLeadTime := calcLt( PRDTMP->B1_COD )
				cLeadTime := 'C'
			else
				// Posiciona no fornecedor e loja
				if SA2->( DBSeek( FWxFilial( 'SA2' ) + cFornece + cLoja ) )
					if SA2->A2_X_LTIME > 0
						nLeadTime := SA2->A2_X_LTIME
						cLeadTime := 'F'		// Fornecedor
					else
						nLeadTime := calcLt( PRDTMP->B1_COD, cFornece, cLoja )
						cLeadTime := 'C'		// Calculado					
					endif
				endif
			endif 
			
			// Comando para leitura do índice de giro dos produtos
			nIndGir  := 0
    		nConMed  := 0
			nDUteis  := 0
			nVenda   := 0
			nConsumo := 0
			nQtdProd := 0
			nQtdDoc  := 0

			if lIsLote
				// Caminho em lote (Fase 3): agregados ja calculados em bloco por fMonLotSD, leitura em memoria
				HMGet( hQtdSai, PRDTMP->B1_COD, @nQtdProd )
				nAuxHM := 0
				HMGet( hQtdOp, PRDTMP->B1_COD, @nAuxHM )
				nQtdProd += nAuxHM
				HMGet( hVenda, PRDTMP->B1_COD, @nVenda )
				HMGet( hConsum, PRDTMP->B1_COD, @nConsumo )
				HMGet( hPedido, PRDTMP->B1_COD, @nQtdDoc )
				nAuxHM := 0
				HMGet( hOps, PRDTMP->B1_COD, @nAuxHM )
				nQtdDoc += nAuxHM
				nDUteis := nDUteisLt
			else
				// Caminho legado: EXATAMENTE o codigo original, produto a produto (B1_CODANT ou inclusao recente)
				for nX := 1 to len( aPerProd )

					cQuery := "SELECT "+ CEOL
					cQuery += "	COUNT(*) QTD_PRODUTO " + CEOL
					cQuery += "FROM "+ RetSqlName( "SD2" ) +" D2 " + CEOL
					cQuery += "WHERE D2.D2_FILIAL  = '"+ FWxFilial( 'SD2' ) +"' " + CEOL
					cQuery += "  AND D2.D2_COD     = '"+ aPerProd[nX][01] +"' " + CEOL
					cQuery += "  AND D2.D2_TIPO    = 'N' "+ CEOL
					cQuery += "  AND D2.D2_EMISSAO BETWEEN '"+ DtoS( aPerProd[nX][02] ) +"' AND '"+ DtoS( aPerProd[nX][03] ) +"' " + CEOL
					if ! lTrfFil
						cQuery += "  AND D2.D2_CLIENTE <> '"+ PADR( SubStr( SM0->M0_CGC, 01, 08 ), TAMSX3('D2_CLIENTE')[1], ' ' ) +"' " + CEOL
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
						// Parâmetro 2: Indica a query padrão do sistema
						// Retorno esperado: query completa modificada ou incrementada pronta para execução
						xPEPNC08 := ExecBlock( 'PEPNC08', .F., .F., { 1, cQuery } )
						if ValType( xPEPNC08 ) == 'C' .and. ! Empty( xPEPNC08 )
							cQuery := xPEPNC08
						endif
					endif

					DBUseArea( .T., 'TOPCONN', TcGenQry(,,cQuery), 'INDPRO', .F., .T. )
					if !INDPRO->( EOF() )
						nQtdProd += INDPRO->QTD_PRODUTO
					EndIf
					INDPRO->( DBCloseArea() )

					// Conta quantas vezes a MP apareceu em Ordens de Produção
					cQuery := "SELECT "
					cQuery += "  COUNT(*) QTD_PRODUTO "+ CEOL 
					cQuery += "FROM "+ RetSqlName( 'SD3' ) +" D3 " + CEOL
					cQuery += "WHERE D3.D3_FILIAL  = '"+ FWxFilial( 'SD3' ) +"' "+ CEOL
					cQuery += "  AND D3.D3_COD     = '"+ aPerProd[nX][01] +"' " + CEOL
					cQuery += "  AND D3.D3_EMISSAO BETWEEN '"+ DtoS( aPerProd[nX][02] ) +"' AND '"+ DtoS( aPerProd[nX][03] ) +"' " + CEOL
					cQuery += "  AND D3.D3_TM     >= '500' " + CEOL
					cQuery += "  AND ( D3.D3_OP     <> '"+ Space( TAMSX3('D3_OP')[1] ) +"' OR D3.D3_CF = 'RE0' ) " + CEOL
					cQuery += "  AND D3.D3_ESTORNO = ' ' " + CEOL
					cQuery += "  AND D3.D_E_L_E_T_ = ' ' "
				
					if lPEPNC08
						// Ponto de entrada que permite modificar a query de análise das movimentações de saída para o produto
						// Parâmetro 1: Indica o local da chamada do PE, sendo 1- contagem dos registros de saída do produto
						//													   2- contagem dos registros de movimentações internas ou OPs para o produto
						//													   3- soma das quantidades de saída do produto
						//													   4- soma das quantidades de movimentações internas ou OPs para o produto
						//													   5- conta quantos documentos de saída foram emitidos no período
						//													   6- conta quantas movimentações ou ops foram feitas no período
						// Parâmetro 2: Indica a query padrão do sistema
						// Retorno esperado: query completa modificada ou incrementada pronta para execução
						xPEPNC08 := ExecBlock( 'PEPNC08', .F., .F., { 2, cQuery } )
						if ValType( xPEPNC08 ) == 'C' .and. ! Empty( xPEPNC08 )
							cQuery := xPEPNC08
						endif
					endif

					DBUseArea( .T., 'TOPCONN', TcGenQry(,,cQuery), 'INDPRO', .F., .T. )
					if !INDPRO->( EOF() )
						nQtdProd += INDPRO->QTD_PRODUTO
					EndIf
					INDPRO->( DBCloseArea() )
				
					// Verifica se a faixa de data a ser analisada é maior ou igual a data de inclusao do produto no sistema
					nDUteis += countDays( aPerProd[nX][02], aPerProd[nX][03] )
				
					cQuery := "SELECT COALESCE(SUM(D2.D2_QUANT),0) AS QTD_TOTAL FROM "+ RetSqlName( 'SD2' ) +" D2 " + CEOL
				
					cQuery += "INNER JOIN "+ RetSqlName( 'SF4' ) +" F4 " + CEOL
					cQuery += " ON F4.F4_FILIAL  = '"+ FWxFilial( 'SF4' ) +"' "+ CEOL
					cQuery += "AND F4.F4_CODIGO  = D2.D2_TES "+ CEOL
					cQuery += "AND F4.F4_ESTOQUE = 'S' "+ CEOL
					cQuery += "AND F4.D_E_L_E_T_ = ' ' "+ CEOL

					cQuery += "WHERE D2.D2_FILIAL  = '"+ FWxFilial( 'SD2' ) +"' "+ CEOL
					cQuery += "  AND D2.D2_TIPO    = 'N' "+ CEOL
					cQuery += "  AND D2.D2_EMISSAO BETWEEN '"+ DtoS( aPerProd[nX][02] ) +"' AND '"+ DtoS( aPerProd[nX][03] ) +"' " + CEOL
					if ! lTrfFil
						cQuery += "  AND D2.D2_CLIENTE <> '"+ PADR(SubStr( SM0->M0_CGC, 01, 08 ),TAMSX3('C5_CLIENTE')[1], ' ' ) +"' " + CEOL
					endif
					cQuery += "  AND D2.D2_COD     = '"+ aPerProd[nX][01] +"' " + CEOL
					cQuery += "  AND D2.D_E_L_E_T_ = ' ' " + CEOL
				
					if lPEPNC08
						// Ponto de entrada que permite modificar a query de análise das movimentações de saída para o produto
						// Parâmetro 1: Indica o local da chamada do PE, sendo 1- contagem dos registros de saída do produto
						//													   2- contagem dos registros de movimentações internas ou OPs para o produto
						//													   3- soma das quantidades de saída do produto
						//													   4- soma das quantidades de movimentações internas ou OPs para o produto
						//													   5- conta quantos documentos de saída foram emitidos no período
						//													   6- conta quantas movimentações ou ops foram feitas no período
						// Parâmetro 2: Indica a query padrão do sistema
						// Retorno esperado: query completa modificada ou incrementada pronta para execução
						xPEPNC08 := ExecBlock( 'PEPNC08', .F., .F., { 3, cQuery } )
						if ValType( xPEPNC08 ) == 'C' .and. ! Empty( xPEPNC08 )
							cQuery := xPEPNC08
						endif
					endif
					DBUseArea( .T., 'TOPCONN', TcGenQry(,,cQuery), "MEDCON", .F., .T. )
					nVenda += MEDCON->QTD_TOTAL
					MEDCON->( DbCloseArea() )
				
					cQuery := "SELECT COALESCE(SUM(D3.D3_QUANT),0) AS QTD_TOTAL FROM "+ RetSqlName( 'SD3' ) +" D3 " + CEOL
					cQuery += "WHERE D3.D3_FILIAL = '"+ FWxFilial( 'SD3' ) +"' "+ CEOL
					cQuery += "  AND D3.D3_COD    = '"+ aPerProd[nX][01] +"' " + CEOL
					cQuery += "  AND D3.D3_EMISSAO BETWEEN '"+ DtoS( aPerProd[nX][02] ) +"' AND '"+ DtoS( aPerProd[nX][03] ) +"' " + CEOL
					cQuery += "  AND D3.D3_TM     >= '500' " + CEOL
					cQuery += "  AND ( D3.D3_OP     <> '"+ Space( TAMSX3('D3_OP')[1] ) +"' OR D3.D3_CF = 'RE0' ) " + CEOL
					cQuery += "  AND D3.D3_ESTORNO = ' ' " + CEOL
					cQuery += "  AND D3.D_E_L_E_T_ = ' ' " 

					if lPEPNC08
						// Ponto de entrada que permite modificar a query de análise das movimentações de saída para o produto
						// Parâmetro 1: Indica o local da chamada do PE, sendo 1- contagem dos registros de saída do produto
						//													   2- contagem dos registros de movimentações internas ou OPs para o produto
						//													   3- soma das quantidades de saída do produto
						//													   4- soma das quantidades de movimentações internas ou OPs para o produto
						//													   5- conta quantos documentos de saída foram emitidos no período
						//													   6- conta quantas movimentações ou ops foram feitas no período
						// Parâmetro 2: Indica a query padrão do sistema
						// Retorno esperado: query completa modificada ou incrementada pronta para execução
						xPEPNC08 := ExecBlock( 'PEPNC08', .F., .F., { 4, cQuery } )
						if ValType( xPEPNC08 ) == 'C' .and. ! Empty( xPEPNC08 )
							cQuery := xPEPNC08
						endif
					endif
					DBUseArea( .T., 'TOPCONN', TcGenQry(,,cQuery), "MEDCON", .F., .T. )
					nConsumo += MEDCON->QTD_TOTAL
					MEDCON->( DbCloseArea() )

				next nX

				cQuery := "SELECT "+ CEOL
				cQuery += "	 COUNT( DISTINCT CONCAT( D2.D2_DOC, D2.D2_SERIE ) ) QTD_PEDIDOS "+ CEOL
				cQuery += "FROM "+ RetSqlName( "SD2" ) +" D2 " + CEOL
				cQuery += "WHERE D2.D2_FILIAL  = '"+ FWxFilial( 'SD2' ) +"' " + CEOL
				cQuery += "  AND D2.D2_TIPO    = 'N' "+ CEOL
				cQuery += "  AND D2.D2_EMISSAO BETWEEN '"+ DtoS( aPerProd[len(aPerProd)][02] ) +"' AND '"+ DtoS( aPerProd[1][03] ) +"' " + CEOL
				if ! lTrfFil
					cQuery += "  AND D2.D2_CLIENTE <> '"+ PADR( SubStr( SM0->M0_CGC, 01, 08 ), TAMSX3('D2_CLIENTE')[1], ' ' ) +"' " + CEOL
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
					// Parâmetro 2: Indica a query padrão do sistema
					// Retorno esperado: query completa modificada ou incrementada pronta para execução
					xPEPNC08 := ExecBlock( 'PEPNC08', .F., .F., { 5, cQuery } )
					if ValType( xPEPNC08 ) == 'C' .and. ! Empty( xPEPNC08 )
						cQuery := xPEPNC08
					endif
				endif
				DBUseArea( .T., 'TOPCONN', TcGenQry(,,cQuery), 'INDPRO', .F., .T. )
				if !INDPRO->( EOF() )
					nQtdDoc  += INDPRO->QTD_PEDIDOS
				EndIf
				INDPRO->( DBCloseArea() )

				// Conta quantas vezes a MP apareceu em Ordens de Produção
				cQuery := "SELECT "
				if TCGetDB() $ "ORACLE" 
					cQuery += "  COUNT( DISTINCT SUBSTR( D3.D3_OP,01, 06 ) ) QTD_OP " + CEOL
				else
					cQuery += "  COUNT( DISTINCT SUBSTRING( D3.D3_OP,01, 06 ) ) QTD_OP " + CEOL
				endif
				cQuery += "FROM "+ RetSqlName( 'SD3' ) +" D3 " + CEOL
				cQuery += "WHERE D3.D3_FILIAL  = '"+ FWxFilial( 'SD3' ) +"' "+ CEOL
				cQuery += "  AND D3.D3_EMISSAO BETWEEN '"+ DtoS( aPerProd[len(aPerProd)][02] ) +"' AND '"+ DtoS( aPerProd[1][03] ) +"' " + CEOL
				cQuery += "  AND D3.D3_TM     >= '500' " + CEOL
				cQuery += "  AND D3.D3_OP     <> '"+ Space( TAMSX3('D3_OP')[1] ) +"' " + CEOL
				cQuery += "  AND D3.D3_ESTORNO = ' ' " + CEOL
				cQuery += "  AND D3.D_E_L_E_T_ = ' ' "
			
				if lPEPNC08
					// Ponto de entrada que permite modificar a query de análise das movimentações de saída para o produto
					// Parâmetro 1: Indica o local da chamada do PE, sendo 1- contagem dos registros de saída do produto
					//													   2- contagem dos registros de movimentações internas ou OPs para o produto
					//													   3- soma das quantidades de saída do produto
					//													   4- soma das quantidades de movimentações internas ou OPs para o produto
					//													   5- conta quantos documentos de saída foram emitidos no período
					//													   6- conta quantas movimentações ou ops foram feitas no período
					// Parâmetro 2: Indica a query padrão do sistema
					// Retorno esperado: query completa modificada ou incrementada pronta para execução
					xPEPNC08 := ExecBlock( 'PEPNC08', .F., .F., { 6, cQuery } )
					if ValType( xPEPNC08 ) == 'C' .and. ! Empty( xPEPNC08 )
						cQuery := xPEPNC08
					endif
				endif
				DBUseArea( .T., 'TOPCONN', TcGenQry(,,cQuery), 'INDPRO', .F., .T. )
				if !INDPRO->( EOF() )
					nQtdDoc  += INDPRO->QTD_OP
				EndIf
				INDPRO->( DBCloseArea() )
			endif
			
			// Calcula o índice de giro do produto
			nIndGir := Round(((nQtdProd / nQtdDoc)*100),6 )

			// Venda e consumo
			if (nVenda + nConsumo) != 0
				if nDUteis == 0
					nConMed := Round((nVenda+nConsumo) / 1,4)
				else
					nConMed := Round((nVenda+nConsumo) / nDUteis,4)
				endif
			Else
				nConMed := 0.0001
			EndIf

			// Pré-cálculo das médias para o tipo de período "Misto" do gráfico (item 21a) - só processa quando os
			// campos já existirem no dicionário da tabela de índices, evitando erro em ambientes ainda não migrados
			nCM12M := 0
			nCM06M := 0
			nCM03M := 0
			nCMAnt := 0
			nCM12M := getMedia( cFilAnt, PRDTMP->B1_COD, 12 )
			nCM06M := getMedia( cFilAnt, PRDTMP->B1_COD, 6 )
			nCM03M := getMedia( cFilAnt, PRDTMP->B1_COD, 3 )
			nCMAnt := getMesAnt( cFilAnt, PRDTMP->B1_COD )

			// Guarda a quantidade de dias considerados na média antes da variável ser reutilizada (análise reversa)
			if nDUteis == 0
				nDiasAna := 1
			else
				nDiasAna := nDUteis
			endif

    		lEvento := .F.
    		cMsg    := ""
    		nPrjEst := 0
    		dPrjAux := dHoje
    		nDUteis := 0
			lWF     := .F.

			// PE para manipulação do saldo atual do produto
			if lPEPNC04
				nEstoque  := ExecBlock( "PEPNC04", .F., .F., { aConfig, PRDTMP->B1_COD, PRDTMP->ESTOQUE } )
			else
				nEstoque := PRDTMP->ESTOQUE
			endif

    		// Calcula duração do estoque do produto baseado nas variáveis: consumo médio, estoque disponível, quantidade já comprada e data de previsão de entrega do fornecedor
			if aConfig[24] == "S"
				nQtdAtual := nEstoque - PRDTMP->EMPENHO
			else
				nQtdAtual := nEstoque
			endif
    		nPrjEst := Round( ( nQtdAtual + PRDTMP->QTDCOMP )/nConMed, 0 ) 
    		if nPrjEst > 999 
    			nPrjEst := 999
    		Else
				// Tratativa para os casos em que ocorrer do produto ficar com estoque negativo
    			if nPrjEst < 0
					nPrjEst := 0
				endif
    			if nPrjEst < ( aConfig[01] + nLeadTime )
    				lEvento := .T.
					if nPrjEst == 0
						cMsg    := 'ATENÇÃO! Ruptura de estoque identificada!'
						lWF     := .T.
					Else
						
						// Verifica a duração do estoque considerando dias úteis ou dias corridos de acordo com o parâmetro
						if aConfig[15] == "C"
			    			dPrjAux := dHoje + nPrjEst
			    		Else
			    			nAux := 0
			    			nDUteis := 0
			    			While nDUteis < nPrjEst
								nDUteis := DateWorkDay( dHoje, dHoje + nAux, .T. /* lSaturday */, .F. /* lSunday */, .F. /* lHoliday */ )	
			    				nAux++
			    			EndDo
			    			dPrjAux := dHoje + nAux
			    		EndIf
						
						cMsg    := 'Risco de ruptura em '+ DtoC( dPrjAux )
						lWF     := .T.
					EndIf
    			EndIf
    		EndIf
    		
    		// Verifica se tem produto já comprado que esteja com previsão de entrega vencida
    		If PRDTMP->QTDCOMP > 0 .and. StoD( PRDTMP->PRVENT ) < dHoje
	    		
	    		// Verifica a possibilidade de ruptura de acordo com a configuração (dias úteis ou dias corridos)
				if aConfig[24] == "S"
					nQtdAtual := nEstoque - PRDTMP->EMPENHO
				else
					nQtdAtual := nEstoque
				endif
				if Round( nQtdAtual/nConMed, 0 ) < aConfig[01] 
					if aConfig[15] == "C"
		    			dPrjAux := dHoje + Round( nQtdAtual/nConMed, 0 )
		    		Else
		    			nDUteis := 0 
		    			nAux    := 0
		    			While nDUteis < Round( nQtdAtual/nConMed, 0 )
							nDUteis := DateWorkDay( dHoje, dHoje + nAux, .T. /* lSaturday */, .F. /* lSunday */, .F. /* lHoliday */ )
		    				nAux++
		    			EndDo
		    			dPrjAux := dHoje + nAux
		    		EndIf
	    		EndIf
	    		
	    		lEvento := .T.
	    		nRoundAux := Round( nQtdAtual/nConMed, 0 )
	    		if nRoundAux > aConfig[01]
	    			cSufAux := ', mas sem risco de ruptura pelos próximos '+ AllTrim( cValToChar( aConfig[01] ) ) +' dias'
	    		elseif nRoundAux == 0
	    			cSufAux := ' e está sem estoque disponível'
	    		elseif nRoundAux < aConfig[01]
	    			cSufAux := '. Risco de ruptura em '+ DtoC( dPrjAux )
	    		else
	    			cSufAux := ''
	    		endif
	    		cMsg    := "Compra com atraso na entrega"+ cSufAux +"."
				if Round( nQtdAtual/nConMed, 0 ) < aConfig[01]
					lWF := .T.
				endif
			EndIf
    		
    		// Trata exceções dos eventos para os produtos sinalizados manualmente pelo operador
    		// if lEvento
    		// 	DBSelectArea( cZB6 )
    		// 	(cZB6)->( DBSetOrder( 1 ) )
    		// 	If DBSeek( xFilial( cZB6 ) + PRDTMP->B1_COD )
    		// 		if (cZB6)->( FieldGet( FieldPos( cZB6 +'_DTLIM' ) ) ) >= dHoje
    		// 			cMsg    := "IGNORA AUTO: "+ cMsg
			// 			lWF     := .F.
    		// 		EndIf
    		// 	EndIf
    		// EndIf
    		
    		aInfPrd := { aConfig[01] /*nDias*/,;
    		             nLeadTime /*nLdTime*/,;
    		             nPrjEst,;
    		             nConMed,;
    		             PRDTMP->B1_LM /*nLotMin*/,;
    		             PRDTMP->B1_QE /*nQtdEmb*/,;
						 PRDTMP->B1_LE /* nLotEco */,;
						 PRDTMP->B1_EMIN /* nEstSeg */,;
						 nEstoque,; 
						 PRDTMP->EMPENHO,;
						 PRDTMP->QTDCOMP,;
						 PRDTMP->QTDSOL /*nQtdSol*/,;
						 PRDTMP->ORDPROD /* nQtdPrd */ }

    		// Calcula necessidade de compra do material
			cPerfil := SB1->B1_X_PERCA
			if Empty( cPerfil )		// Quando vazio, usa o perfil default
				cPerfil := cPerfDef
			endif
    		nQtdCom := fCalNec( aInfPrd, cPerfil )
    		
    		// Valida existência de chave primária da tabela
    		lInclui := ! (cZB3)->( DbSeek( cFilAnt + PRDTMP->B1_COD + DtoS( dHoje ) ) ) 

			ConOut( FunName() + ' - ' + DtoC( dHoje ) + ' - ' + Time() + ' - ' + cValToChar( nAtu ) + '/' + cValToChar( nQtd ) + ' - GRAVANDO DADOS DO PRODUTO '+ AllTrim( SubStr( PRDTMP->B1_DESC, 01, 30 ) ) +' ( '+ AllTrim( PRDTMP->B1_COD ) +' )' )
			
			RecLock( cZB3, lInclui )
			if lInclui
				( cZB3 )->( FieldPut( FieldPos( 'FILIAL' ), cFilAnt ) )
				( cZB3 )->( FieldPut( FieldPos( 'PROD'   ), PRDTMP->B1_COD ) )
				( cZB3 )->( FieldPut( FieldPos( 'DTREF'  ), dHoje ) )
			endif
			( cZB3 )->( FieldPut( FieldPos( 'INDINC' ), nIndGir ) )
			( cZB3 )->( FieldPut( FieldPos( 'CONMED' ), nConMed ) )
			( cZB3 )->( FieldPut( FieldPos( 'TMPGIR' ), aConfig[14] ) )
			( cZB3 )->( FieldPut( FieldPos( 'TPDIAS' ), aConfig[15] ) )
			( cZB3 )->( FieldPut( FieldPos( 'PRJEST' ), nPrjEst ) )
			( cZB3 )->( FieldPut( FieldPos( 'NECCOM' ), nQtdCom ) )
			( cZB3 )->( FieldPut( FieldPos( 'SALDO'  ), nEstoque ) ) 
			( cZB3 )->( FieldPut( FieldPos( 'QTDEMP' ), PRDTMP->EMPENHO ) ) 
			( cZB3 )->( FieldPut( FieldPos( 'QTDCOM' ), PRDTMP->QTDCOMP ) )
			( cZB3 )->( FieldPut( FieldPos( 'LDTIME' ), nLeadTime ) )
			( cZB3 )->( FieldPut( FieldPos( 'PRVENT' ), StoD( PRDTMP->PRVENT ) ) )
			if lEvento
				cAvisoAux := 'S'
			else
				cAvisoAux := 'N'
			endif
			( cZB3 )->( FieldPut( FieldPos( 'AVISO'  ), cAvisoAux ) )
			( cZB3 )->( FieldPut( FieldPos( 'MSG'    ), cMsg ) )	
			if "IGNORA" $ cMsg
				cJustAux := aConfig[18]
			else
				cJustAux := Space( 3 )
			endif
			( cZB3 )->( FieldPut( FieldPos( 'JUSTIF' ), cJustAux ) )
			( cZB3 )->( FieldPut( FieldPos( 'CM12M' ), nCM12M ) )
			( cZB3 )->( FieldPut( FieldPos( 'CM06M' ), nCM06M ) )
			( cZB3 )->( FieldPut( FieldPos( 'CM03M' ), nCM03M ) )
			( cZB3 )->( FieldPut( FieldPos( 'CMANT' ), nCMAnt ) )
			( cZB3 )->( MsUnlock() )

			// Snapshot dos dados do produto para a fase de análise reversa de estruturas (U_JSREVEST)
			// Layout: 01-ConMed 02-Venda 03-Consumo 04-Dias 05-Estoque 06-Empenho 07-QtdComp 08-QtdSol 09-OrdProd 10-LotMin 11-QtdEmb 12-LotEco 13-EstSeg 14-LeadTime 15-Perfil 16-NecCom 17-PrjEst
			if lAnaRev
				HMSet( oSnap, PRDTMP->B1_COD, { nConMed, nVenda, nConsumo, nDiasAna,;
				                                nEstoque, PRDTMP->EMPENHO, PRDTMP->QTDCOMP, PRDTMP->QTDSOL, PRDTMP->ORDPROD,;
				                                PRDTMP->B1_LM, PRDTMP->B1_QE, PRDTMP->B1_LE, PRDTMP->B1_EMIN,;
				                                nLeadTime, cPerfil, nQtdCom, nPrjEst } )
			endif

			// Adiciona no vetor de workflow para notificar comprador quanto a necessidade de atenção
			if lWF .and. ( len( aDataWF ) == 0 .or. aScan( aDataWF, {|x| x[1] == PRDTMP->B1_COD } ) == 0 )
				if aConfig[15] == 'C'
					cTpDiaAux := 'Corridos'
				else
					cTpDiaAux := 'Úteis'
				endif
				aAdd( aDataWF, { PRDTMP->B1_COD,;
								 nConMed,;
								 cTpDiaAux,;
								 nPrjEst,;
								 nQtdCom,;
								 nEstoque,; 
								 PRDTMP->EMPENHO,;
								 PRDTMP->QTDCOMP,;
								 nLeadTime,;
								 StoD( PRDTMP->PRVENT ),;
								 cMsg } )
			endif			

    		PRDTMP->( DbSkip() )
    	EndDo
    EndIf
    
    PRDTMP->( DbCloseArea() )

    // Encerra a área de PNC_PROD_ só se foi esta chamada que a abriu (lZB3Own) - a partir daqui a
    // rotina só referencia esta tabela por SQL cru (TcSQLExec), não mais via alias (cZB3)->(...),
    // mas se GMPAICOM (ou outra chamada) ainda está com a área aberta, não é esta rotina quem fecha
    if lZB3Own
        ( cZB3 )->( DBCloseArea() )
    endif

    // Fase de análise reversa de estruturas: deriva a sugestão de compra dos componentes a partir da demanda dos produtos finais
    if lAnaRev
    	ConOut( FunName() + ' - ' + DtoC( dHoje ) + ' - ' + Time() + ' - INICIANDO ANALISE REVERSA DE ESTRUTURAS...' )
    	if U_JSREVEST( aConfig, aPerAna, oSnap, dHoje )
    		ConOut( FunName() + ' - ' + DtoC( dHoje ) + ' - ' + Time() + ' - ANALISE REVERSA DE ESTRUTURAS FINALIZADA' )
    	else
    		ConOut( FunName() + ' - ' + DtoC( dHoje ) + ' - ' + Time() + ' - ANALISE REVERSA NAO EXECUTADA (VERIFIQUE OS LOGS)' )
    	endif
    endif
	
	if lMVPNC12
		PutMV( 'MV_X_PNC12', cDtTime )
	endif

	// Verifica se o campo referente ao código de justificativa padrão já foi adicionado ao vetor de parâmetros
	if Len( aConfig ) >= 18 .and. !Empty( aConfig[18] )
		
		ConOut( "GMINDPRO - "+ Time() +" - JUSTIFICANDO NOTIFICACOES NAO TRATADAS DE DIAS ANTERIORES... " )
		
		cQuery := "UPDATE "+ cZB3 +" SET "+ "JUSTIF = '"+ aConfig[18] +"' "
		cQuery += "WHERE "+ "FILIAL "+ "= '"+cFilAnt+"'" + " "
		cQuery += "  AND "+ "AVISO  = 'S' "
		cQuery += "  AND "+ "JUSTIF = '"+ Space( 3 ) +"' "
		cQuery += "  AND "+ "DTREF   < '"+ DtoS( dHoje ) +"' " 
		cQuery += "  AND D_E_L_E_T_ = ' ' "
		
		If TcSQLExec( cQuery ) < 0
			 ConOut( "GMINDPRO - "+ Time() +" - ERRO DURANTE EXECUCAO DO COMANDO: " + CEOL +;
			         cQuery + CEOL +;
			         Replicate( '-', 50 ) + CEOL +;
			         TCSQLError() )
		EndIf
		
	EndIf

	// Verifica a quantidade de dias que o sistema deve manter de histórico de cálculos para os produtos
	if aConfig[25] > 0
		ConOut( "GMINDPRO - "+ Time() +": ELIMINANDO SALDO HISTORICO DE CALCULOS" )
		cQuery := "DELETE FROM "+ cZB3 +" WHERE "+ "FILIAL = '"+ cFilAnt +"' AND "+ "DTREF < '"+ DtoS( dHoje-aConfig[25] ) +"' " 
		If TcSQLExec( cQuery ) < 0
			 ConOut( "GMINDPRO - "+ Time() +" - ERRO DURANTE EXECUCAO DO COMANDO: " + CEOL +;
			         cQuery + CEOL +;
			         Replicate( '-', 50 ) + CEOL +;
			         TCSQLError() )
		EndIf
	endif

	// Elimina histórico de cálculos da análise reversa (mesma política de retenção da tabela de índices)
	if lAnaRev .and. aConfig[25] > 0 .and. TCCanOpen( "PNC_RVCALC_"+ cEmpAnt )
		ConOut( "GMINDPRO - "+ Time() +": ELIMINANDO HISTORICO DE CALCULOS DA ANALISE REVERSA" )
		cQuery := "DELETE FROM PNC_RVCALC_"+ cEmpAnt +" WHERE FILIAL = '"+ cFilAnt +"' AND DTCALC < '"+ DtoS( dHoje-aConfig[25] ) +"' "
		If TcSQLExec( cQuery ) < 0
			 ConOut( "GMINDPRO - "+ Time() +" - ERRO DURANTE EXECUCAO DO COMANDO: " + CEOL +;
			         cQuery + CEOL +;
			         Replicate( '-', 50 ) + CEOL +;
			         TCSQLError() )
		EndIf
	endif

	// Validações para disparo de workflow
	// 1. Valida se tem conteúdo pra enviar
	// 2. Valida se a estrutura existe (ou foi criada com sucesso) 
	// 3. Verifica se tem e-mail cadastrado para receber o workflow
	aAuxWF := wfStruct()
	if len( aDataWF ) > 0 .and. len( aAuxWF ) > 0 .and. aAuxWF[1] .and. !Empty( aConfig[23] )

		oProcess := TWFProcess():new( "JSPAICOM", OemToAnsi( 'Alertas de Ruptura' ) )
		oProcess:NewTask( "RUPTURA", aAuxWF[2] )
		oProcess:cSubject := "[PAINEL DE COMPRAS] Alerta(s) de Ruptura "+ cDtTime
		oProcess:cTo      := AllTrim( aConfig[23] )		

		oHTML := oProcess:oHTML
		oHTML:ValByName("EMPRESA", OemToAnsi( SM0->M0_FILIAL ) )
		oHTML:ValByName("TITULOMSG", OemToAnsi( "Foram identificados produtos com risco de ruptura de estoque..." ) )
		oHTML:ValByName("DATAHORA", OemToAnsi( cDtTime ) )
		
		for nX := 1 to len( aDataWF )
			nLin++	

            if nLin % 2 != 0
                cColor := "#dcdcdc"
            Else
                cColor := "#fff"
            EndIf
            
            aAdd((oHTML:ValByName("IT.CLPRODUTO"     )), cColor  )
			aAdd((oHTML:ValByName("IT.PRODUTO"       )), AllTrim( aDataWF[nX][1] ) )
			aAdd((oHTML:ValByName("IT.CLDESCRICAO"   )), cColor  )
			aAdd((oHTML:ValByName("IT.DESCRICAO"     )), AllTrim( RetField( 'SB1', 1, FWxFilial( 'SB1' ) + aDataWF[nX][1], 'B1_DESC' ) ) )
			aAdd((oHTML:ValByName("IT.CLCONSUMO"     )), cColor  )
            aAdd((oHTML:ValByName("IT.CONSUMO"       )), AllTrim( Transform( aDataWF[nX][2], "@E 999,999,999.9999" ) ) )
			aAdd((oHTML:ValByName("IT.CLTIPODIA"     )), cColor  )
            aAdd((oHTML:ValByName("IT.TIPODIA"       )), AllTrim( aDataWF[nX][3] ) )
			aAdd((oHTML:ValByName("IT.CLDURACAO"     )), cColor  )
            aAdd((oHTML:ValByName("IT.DURACAO"       )), AllTrim( Transform( aDataWF[nX][4], "@E 999" ) ) )
			aAdd((oHTML:ValByName("IT.CLNECESSIDADE" )), cColor  )
            aAdd((oHTML:ValByName("IT.NECESSIDADE"   )), AllTrim( Transform( aDataWF[nX][5], "@E 999,999,999.99" ) ) )
			aAdd((oHTML:ValByName("IT.CLESTOQUE"     )), cColor  )
            aAdd((oHTML:ValByName("IT.ESTOQUE"       )), AllTrim( Transform( aDataWF[nX][6], "@E 999,999,999.99" ) ) )
			aAdd((oHTML:ValByName("IT.CLEMPENHO"     )), cColor  )
            aAdd((oHTML:ValByName("IT.EMPENHO"       )), AllTrim( Transform( aDataWF[nX][7], "@E 999,999,999.99" ) ) )
			aAdd((oHTML:ValByName("IT.CLCOMPRADO"    )), cColor  )
            aAdd((oHTML:ValByName("IT.COMPRADO"      )), AllTrim( Transform( aDataWF[nX][8], "@E 999,999,999.99" ) ) )
			aAdd((oHTML:ValByName("IT.CLPREVISAO"    )), cColor  )
            aAdd((oHTML:ValByName("IT.PREVISAO"      )), AllTrim( DtoC( aDataWF[nX][10] ) ) )
			aAdd((oHTML:ValByName("IT.CLLDTIME"      )), cColor  )
            aAdd((oHTML:ValByName("IT.LDTIME"        )), AllTrim( Transform( aDataWF[nX][9], "@E 999" ) ) )
			aAdd((oHTML:ValByName("IT.CLMENSAGEM"    )), cColor  )
            aAdd((oHTML:ValByName("IT.MENSAGEM"      )), AllTrim( aDataWF[nX][11] ) )
		next nX

		oProcess:Start()
		oProcess:Finish()
	    WFSENDMAIL()

	endif

	// Prepara desconexão da rotina automática
	if ! lManual
		ConOut( FunName() + ' - ' + DtoC( dHoje ) + ' - ' + Time() + ' - ' + 'DESCONECTANDO DA EMPRESA '+ cEmpAnt +' E FILIAL '+ cFilAnt +'!' )
		RESET ENVIRONMENT
	EndIf
	
	// Contagem de tempo de processamento (fim) - calcula o tempo total decorrido entre inicio e
	// termino, tratando corretamente a virada de dia caso a execucao ultrapasse a meia-noite
	dDtFim    := Date()
	nSegFim   := Seconds()
	nTotalSeg := ( dDtFim - dDtIni ) * 86400 + ( nSegFim - nSegIni )
	nHoras    := Int( nTotalSeg / 3600 )
	nMinutos  := Int( ( nTotalSeg % 3600 ) / 60 )
	nSegRest  := Int( nTotalSeg % 60 )
	cTmpProc  := StrZero( nHoras, 2 ) +':'+ StrZero( nMinutos, 2 ) +':'+ StrZero( nSegRest, 2 )

	ConOut( FunName() + ' - ' + DtoC( dHoje ) + ' - ' + Time() + ' - ' + 'TEMPO TOTAL DE PROCESSAMENTO: '+ cTmpProc +' (hh:mm:ss)' )

	ConOut( FunName() + ' - ' + DtoC( dHoje ) + ' - ' + Time() + ' - ' + 'FIM DA ROTINA DE RECALCULO DE INDICES DO PRODUTO!' )
	
Return ( Nil )


/*/{Protheus.doc} fSepLote
Classifica os produtos do cursor PRDTMP em dois grupos, antes do laco principal de calculo (Fase 3):
caminho em lote (agregacoes calculadas via query unica com GROUP BY) e caminho legado (mantido
identico ao codigo original, produto a produto). Um produto vai para o caminho legado quando tem
B1_CODANT preenchido (multiplos sub-periodos por codigo anterior) OU quando a data de inclusao
efetiva do produto (getDatInc) for posterior ao inicio do periodo padrao de analise (aPerAna[01]) -
ou seja, produto cadastrado recentemente, cuja janela real de analise e menor que a padrao. Nao
executa nenhuma query contra SD2/SD3 (apenas leitura de campos do SB1 ja posicionado e, quando
necessario, do log de inclusao via getDatInc), portanto e uma varredura leve em relacao ao volume
de queries eliminado pelo caminho em lote.
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 16/09/2026
@param aPerAna, array, periodo padrao de analise (aPerAna[01]=inicio, aPerAna[02]=fim)
@param aProdLot, array, (saida, por referencia) codigos de produto classificados no caminho em lote
@param aProdLeg, array, (saida, por referencia) codigos de produto classificados no caminho legado
@param hIsLote, object, (saida) hash cProduto -> .T. para checagem O(1) dentro do laco principal
/*/
static function fSepLote( aPerAna, aProdLot, aProdLeg, hIsLote )

	local cCodAtu  := "" as character
	local dDatIniPr as date

	PRDTMP->( DbGoTop() )
	While ! PRDTMP->( EOF() )

		SB1->( DbGoTo( PRDTMP->RECSB1 ) )
		cCodAtu := AllTrim( PRDTMP->B1_COD )

		if Empty( SB1->B1_CODANT )
			dDatIniPr := getDatInc( aPerAna[01] )
			if dDatIniPr == aPerAna[01]
				aAdd( aProdLot, cCodAtu )
				HMSet( hIsLote, cCodAtu, .T. )
			else
				aAdd( aProdLeg, cCodAtu )
			endif
		else
			aAdd( aProdLeg, cCodAtu )
		endif

		PRDTMP->( DbSkip() )
	EndDo
	PRDTMP->( DbGoTop() )

return Nil

/*/{Protheus.doc} fMonLotSD
Executa em lote (paginado em blocos de ate 500 produtos - MV_X_PNC* nao se aplica aqui, tamanho fixo
por design, ver plano de performance de GMINDPRO) as 6 agregacoes de SD2/SD3 (contagem de saidas,
contagem de OPs/consumo, soma de venda, soma de consumo, pedidos distintos e OPs distintas) para os
produtos classificados no caminho em lote (Fase 3), substituindo as mesmas 6 queries que antes rodavam
uma vez por produto/periodo (ate 14-16 queries por produto). Aciona o PEPNC08 (quando implementado)
uma vez por bloco e por metrica, usando os codigos 11 a 16 (modo lote) - distintos dos codigos 1 a 6
usados pelo caminho legado - preservando o ponto de entrada para clientes que customizam a analise de
movimentacoes atipicas/peculiares (ex.: desconsiderar tipos de movimento de inventario na SD3).
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 16/09/2026
@param aProdLot, array, codigos de produto classificados no caminho em lote
@param aPerAna, array, periodo padrao de analise (aPerAna[01]=inicio, aPerAna[02]=fim)
@param lTrfFil, logical, indica se a filial considera movimentacoes intra-grupo no calculo
@param lPEPNC08, logical, indica se o ponto de entrada PEPNC08 esta implementado
@param hQtdSai, object, hash de saida - contagem de saidas SD2 por produto
@param hQtdOp, object, hash de saida - contagem de OPs/consumo SD3 por produto
@param hVenda, object, hash de saida - soma de venda SD2 por produto
@param hConsum, object, hash de saida - soma de consumo SD3 por produto
@param hPedido, object, hash de saida - pedidos distintos SD2 por produto
@param hOps, object, hash de saida - OPs distintas SD3 por produto
/*/
static function fMonLotSD( aProdLot, aPerAna, lTrfFil, lPEPNC08, hQtdSai, hQtdOp, hVenda, hConsum, hPedido, hOps )

	local nTamD2Cl := TAMSX3('D2_CLIENTE')[1]
	local nTamC5Cl := TAMSX3('C5_CLIENTE')[1]
	local nTamD3Op := TAMSX3('D3_OP')[1]
	local cCGCMtz  := SubStr( SM0->M0_CGC, 01, 08 )
	local cDtIni   := DtoS( aPerAna[01] )
	local cDtFim   := DtoS( aPerAna[02] )
	local nBloco   := 500 as numeric
	local nTotal   := Len( aProdLot ) as numeric
	local nIni     := 0 as numeric
	local nFim     := 0 as numeric
	local aBloco   := {} as array
	local cInList  := "" as character
	local cQuery   := "" as character
	local xPEPNC08 := Nil
	local nI       := 0 as numeric
	local cSubOp   := "" as character

	if TCGetDB() $ "ORACLE"
		cSubOp := "SUBSTR"
	else
		cSubOp := "SUBSTRING"
	endif

	for nIni := 1 to nTotal step nBloco

		nFim := nIni + nBloco - 1
		if nFim > nTotal
			nFim := nTotal
		endif

		aBloco  := {}
		cInList := ""
		for nI := nIni to nFim
			aAdd( aBloco, aProdLot[nI] )
			if ! Empty( cInList )
				cInList += ","
			endif
			cInList += "'"+ aProdLot[nI] +"'"
		next nI

		// Metrica 1/6 - contagem de saidas SD2 (equivalente ao codigo PEPNC08 = 1 no caminho legado)
		cQuery := "SELECT "+ CEOL
		cQuery += "  D2.D2_COD, COUNT(*) QTD_PRODUTO "+ CEOL
		cQuery += "FROM "+ RetSqlName( "SD2" ) +" D2 "+ CEOL
		cQuery += "WHERE D2.D2_FILIAL  = '"+ FWxFilial( 'SD2' ) +"' "+ CEOL
		cQuery += "  AND D2.D2_TIPO    = 'N' "+ CEOL
		cQuery += "  AND D2.D2_EMISSAO BETWEEN '"+ cDtIni +"' AND '"+ cDtFim +"' "+ CEOL
		if ! lTrfFil
			cQuery += "  AND D2.D2_CLIENTE <> '"+ PADR( cCGCMtz, nTamD2Cl, ' ' ) +"' "+ CEOL
		endif
		cQuery += "  AND D2.D2_COD IN ( "+ cInList +" ) "+ CEOL
		cQuery += "  AND D2.D_E_L_E_T_ = ' ' "+ CEOL
		cQuery += "GROUP BY D2.D2_COD "

		if lPEPNC08
			xPEPNC08 := ExecBlock( 'PEPNC08', .F., .F., { 11, cQuery, aBloco } )
			if ValType( xPEPNC08 ) == 'C' .and. ! Empty( xPEPNC08 )
				cQuery := xPEPNC08
			endif
		endif

		DBUseArea( .T., 'TOPCONN', TcGenQry(,,cQuery), 'LOTQ1', .F., .T. )
		LOTQ1->( DbGoTop() )
		While ! LOTQ1->( EOF() )
			HMSet( hQtdSai, AllTrim( LOTQ1->D2_COD ), LOTQ1->QTD_PRODUTO )
			LOTQ1->( DbSkip() )
		EndDo
		LOTQ1->( DBCloseArea() )

		// Metrica 2/6 - contagem de OPs/consumo SD3 (codigo PEPNC08 = 2 no caminho legado)
		cQuery := "SELECT "+ CEOL
		cQuery += "  D3.D3_COD, COUNT(*) QTD_PRODUTO "+ CEOL
		cQuery += "FROM "+ RetSqlName( 'SD3' ) +" D3 "+ CEOL
		cQuery += "WHERE D3.D3_FILIAL  = '"+ FWxFilial( 'SD3' ) +"' "+ CEOL
		cQuery += "  AND D3.D3_EMISSAO BETWEEN '"+ cDtIni +"' AND '"+ cDtFim +"' "+ CEOL
		cQuery += "  AND D3.D3_TM     >= '500' "+ CEOL
		cQuery += "  AND ( D3.D3_OP     <> '"+ Space( nTamD3Op ) +"' OR D3.D3_CF = 'RE0' ) "+ CEOL
		cQuery += "  AND D3.D3_ESTORNO = ' ' "+ CEOL
		cQuery += "  AND D3.D3_COD IN ( "+ cInList +" ) "+ CEOL
		cQuery += "  AND D3.D_E_L_E_T_ = ' ' "+ CEOL
		cQuery += "GROUP BY D3.D3_COD "

		if lPEPNC08
			xPEPNC08 := ExecBlock( 'PEPNC08', .F., .F., { 12, cQuery, aBloco } )
			if ValType( xPEPNC08 ) == 'C' .and. ! Empty( xPEPNC08 )
				cQuery := xPEPNC08
			endif
		endif

		DBUseArea( .T., 'TOPCONN', TcGenQry(,,cQuery), 'LOTQ2', .F., .T. )
		LOTQ2->( DbGoTop() )
		While ! LOTQ2->( EOF() )
			HMSet( hQtdOp, AllTrim( LOTQ2->D3_COD ), LOTQ2->QTD_PRODUTO )
			LOTQ2->( DbSkip() )
		EndDo
		LOTQ2->( DBCloseArea() )

		// Metrica 3/6 - soma de venda SD2, com o mesmo INNER JOIN SF4 do caminho legado (codigo PEPNC08 = 3)
		cQuery := "SELECT "+ CEOL
		cQuery += "  D2.D2_COD, COALESCE(SUM(D2.D2_QUANT),0) QTD_TOTAL "+ CEOL
		cQuery += "FROM "+ RetSqlName( 'SD2' ) +" D2 "+ CEOL
		cQuery += "INNER JOIN "+ RetSqlName( 'SF4' ) +" F4 "+ CEOL
		cQuery += " ON F4.F4_FILIAL  = '"+ FWxFilial( 'SF4' ) +"' "+ CEOL
		cQuery += "AND F4.F4_CODIGO  = D2.D2_TES "+ CEOL
		cQuery += "AND F4.F4_ESTOQUE = 'S' "+ CEOL
		cQuery += "AND F4.D_E_L_E_T_ = ' ' "+ CEOL
		cQuery += "WHERE D2.D2_FILIAL  = '"+ FWxFilial( 'SD2' ) +"' "+ CEOL
		cQuery += "  AND D2.D2_TIPO    = 'N' "+ CEOL
		cQuery += "  AND D2.D2_EMISSAO BETWEEN '"+ cDtIni +"' AND '"+ cDtFim +"' "+ CEOL
		if ! lTrfFil
			cQuery += "  AND D2.D2_CLIENTE <> '"+ PADR( cCGCMtz, nTamC5Cl, ' ' ) +"' "+ CEOL
		endif
		cQuery += "  AND D2.D2_COD IN ( "+ cInList +" ) "+ CEOL
		cQuery += "  AND D2.D_E_L_E_T_ = ' ' "+ CEOL
		cQuery += "GROUP BY D2.D2_COD "

		if lPEPNC08
			xPEPNC08 := ExecBlock( 'PEPNC08', .F., .F., { 13, cQuery, aBloco } )
			if ValType( xPEPNC08 ) == 'C' .and. ! Empty( xPEPNC08 )
				cQuery := xPEPNC08
			endif
		endif

		DBUseArea( .T., 'TOPCONN', TcGenQry(,,cQuery), 'LOTQ3', .F., .T. )
		LOTQ3->( DbGoTop() )
		While ! LOTQ3->( EOF() )
			HMSet( hVenda, AllTrim( LOTQ3->D2_COD ), LOTQ3->QTD_TOTAL )
			LOTQ3->( DbSkip() )
		EndDo
		LOTQ3->( DBCloseArea() )

		// Metrica 4/6 - soma de consumo SD3 (codigo PEPNC08 = 4)
		cQuery := "SELECT "+ CEOL
		cQuery += "  D3.D3_COD, COALESCE(SUM(D3.D3_QUANT),0) QTD_TOTAL "+ CEOL
		cQuery += "FROM "+ RetSqlName( 'SD3' ) +" D3 "+ CEOL
		cQuery += "WHERE D3.D3_FILIAL = '"+ FWxFilial( 'SD3' ) +"' "+ CEOL
		cQuery += "  AND D3.D3_COD    IN ( "+ cInList +" ) "+ CEOL
		cQuery += "  AND D3.D3_EMISSAO BETWEEN '"+ cDtIni +"' AND '"+ cDtFim +"' "+ CEOL
		cQuery += "  AND D3.D3_TM     >= '500' "+ CEOL
		cQuery += "  AND ( D3.D3_OP     <> '"+ Space( nTamD3Op ) +"' OR D3.D3_CF = 'RE0' ) "+ CEOL
		cQuery += "  AND D3.D3_ESTORNO = ' ' "+ CEOL
		cQuery += "  AND D3.D_E_L_E_T_ = ' ' "
		cQuery += "GROUP BY D3.D3_COD "

		if lPEPNC08
			xPEPNC08 := ExecBlock( 'PEPNC08', .F., .F., { 14, cQuery, aBloco } )
			if ValType( xPEPNC08 ) == 'C' .and. ! Empty( xPEPNC08 )
				cQuery := xPEPNC08
			endif
		endif

		DBUseArea( .T., 'TOPCONN', TcGenQry(,,cQuery), 'LOTQ4', .F., .T. )
		LOTQ4->( DbGoTop() )
		While ! LOTQ4->( EOF() )
			HMSet( hConsum, AllTrim( LOTQ4->D3_COD ), LOTQ4->QTD_TOTAL )
			LOTQ4->( DbSkip() )
		EndDo
		LOTQ4->( DBCloseArea() )

		// Metrica 5/6 - pedidos distintos SD2 (codigo PEPNC08 = 5)
		cQuery := "SELECT "+ CEOL
		cQuery += "  D2.D2_COD, COUNT( DISTINCT CONCAT( D2.D2_DOC, D2.D2_SERIE ) ) QTD_PEDIDOS "+ CEOL
		cQuery += "FROM "+ RetSqlName( "SD2" ) +" D2 "+ CEOL
		cQuery += "WHERE D2.D2_FILIAL  = '"+ FWxFilial( 'SD2' ) +"' "+ CEOL
		cQuery += "  AND D2.D2_TIPO    = 'N' "+ CEOL
		cQuery += "  AND D2.D2_EMISSAO BETWEEN '"+ cDtIni +"' AND '"+ cDtFim +"' "+ CEOL
		if ! lTrfFil
			cQuery += "  AND D2.D2_CLIENTE <> '"+ PADR( cCGCMtz, nTamD2Cl, ' ' ) +"' "+ CEOL
		endif
		cQuery += "  AND D2.D2_COD IN ( "+ cInList +" ) "+ CEOL
		cQuery += "  AND D2.D_E_L_E_T_ = ' ' "+ CEOL
		cQuery += "GROUP BY D2.D2_COD "

		if lPEPNC08
			xPEPNC08 := ExecBlock( 'PEPNC08', .F., .F., { 15, cQuery, aBloco } )
			if ValType( xPEPNC08 ) == 'C' .and. ! Empty( xPEPNC08 )
				cQuery := xPEPNC08
			endif
		endif

		DBUseArea( .T., 'TOPCONN', TcGenQry(,,cQuery), 'LOTQ5', .F., .T. )
		LOTQ5->( DbGoTop() )
		While ! LOTQ5->( EOF() )
			HMSet( hPedido, AllTrim( LOTQ5->D2_COD ), LOTQ5->QTD_PEDIDOS )
			LOTQ5->( DbSkip() )
		EndDo
		LOTQ5->( DBCloseArea() )

		// Metrica 6/6 - OPs distintas SD3 (codigo PEPNC08 = 6)
		cQuery := "SELECT "+ CEOL
		cQuery += "  D3.D3_COD, COUNT( DISTINCT "+ cSubOp +"(D3.D3_OP,1,6) ) QTD_OP "+ CEOL
		cQuery += "FROM "+ RetSqlName( 'SD3' ) +" D3 "+ CEOL
		cQuery += "WHERE D3.D3_FILIAL  = '"+ FWxFilial( 'SD3' ) +"' "+ CEOL
		cQuery += "  AND D3.D3_COD     IN ( "+ cInList +" ) "+ CEOL
		cQuery += "  AND D3.D3_EMISSAO BETWEEN '"+ cDtIni +"' AND '"+ cDtFim +"' "+ CEOL
		cQuery += "  AND D3.D3_TM     >= '500' "+ CEOL
		cQuery += "  AND D3.D3_OP     <> '"+ Space( nTamD3Op ) +"' "+ CEOL
		cQuery += "  AND D3.D3_ESTORNO = ' ' "+ CEOL
		cQuery += "  AND D3.D_E_L_E_T_ = ' ' "
		cQuery += "GROUP BY D3.D3_COD "

		if lPEPNC08
			xPEPNC08 := ExecBlock( 'PEPNC08', .F., .F., { 16, cQuery, aBloco } )
			if ValType( xPEPNC08 ) == 'C' .and. ! Empty( xPEPNC08 )
				cQuery := xPEPNC08
			endif
		endif

		DBUseArea( .T., 'TOPCONN', TcGenQry(,,cQuery), 'LOTQ6', .F., .T. )
		LOTQ6->( DbGoTop() )
		While ! LOTQ6->( EOF() )
			HMSet( hOps, AllTrim( LOTQ6->D3_COD ), LOTQ6->QTD_OP )
			LOTQ6->( DbSkip() )
		EndDo
		LOTQ6->( DBCloseArea() )

	next nIni

return Nil

/*/{Protheus.doc} fMelhorFor
Aplica, sobre a lista de candidatos de fornecedor ja resolvida em lote (hFornLt - Fase 3, ver
fMonLotFor/fMonLotPrc/fMonLotFb), o mesmo criterio de ordenacao usado hoje em betterSupplier (aConfig[20]
== '1' -> menor preco, senao menor prazo medio de entrega), sem nenhuma query adicional.
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 16/09/2026
@param aCandidat, array, candidatos do produto em hFornLt - cada item { cFornece, cLoja, nPrazo, nPreco }
@param aConfig, array, vetor de configuracoes da central de compras
@return array, aRet[ cBetterSupplier, cBetterStore ]
/*/
static function fMelhorFor( aCandidat, aConfig )

	local aRet    := {"",""} as array
	local aRegs   := {} as array
	local nI      := 0  as numeric
	local nPrcAux := 0  as numeric

	for nI := 1 to Len( aCandidat )
		if aCandidat[nI][4] == 0
			nPrcAux := 999999999.99
		else
			nPrcAux := aCandidat[nI][4]
		endif
		aAdd( aRegs, { aCandidat[nI][1], aCandidat[nI][2], nPrcAux, aCandidat[nI][3] } )
	next nI

	if Len( aRegs ) > 0
		if aConfig[20] == '1'
			aSort( aRegs,,, { |x, y| x[3] < y[3] } )
		else
			aSort( aRegs,,, { |x, y| x[4] < y[4] } )
		endif
		aRet := { aRegs[1][1], aRegs[1][2] }
	endif

return aRet

/*/{Protheus.doc} fMonLotFor
Executa em lote (paginado em blocos de ate 500 produtos) a query equivalente a qryAvgLt (candidatos de
fornecedor e prazo medio de entrega), para todos os produtos do caminho em lote que nao sao PA e nao
estao em modo "Fabricante" (aConfig[22] <> '1' - esse modo continua resolvido direto por produto, sem
custo de query, ver GMINDPRO). Substitui a chamada de qryAvgLt/REGFOR que antes rodava uma vez por
produto (Fase 3, ver plano de performance de GMINDPRO).
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 16/09/2026
@param aProdFor, array, codigos de produto do caminho em lote elegiveis a resolucao de fornecedor
@param cFornSM0, character, lista de fornecedores do mesmo grupo economico a desconsiderar (montaSM0)
@param hFornLt, object, hash de saida - cProduto -> array de candidatos { cFornece, cLoja, nPrazo, nPreco }
/*/
static function fMonLotFor( aProdFor, cFornSM0, hFornLt )

	local nBloco   := 500 as numeric
	local nTotal   := Len( aProdFor ) as numeric
	local nIni     := 0 as numeric
	local nFim     := 0 as numeric
	local cInList  := "" as character
	local cQuery   := "" as character
	local nI       := 0 as numeric
	local cProdAux := "" as character
	local lTemLT   := SA2->( FieldPos( 'A2_X_LTIME' ) ) > 0
	local aCandAux := {} as array

	for nIni := 1 to nTotal step nBloco

		nFim := nIni + nBloco - 1
		if nFim > nTotal
			nFim := nTotal
		endif

		cInList := ""
		for nI := nIni to nFim
			if ! Empty( cInList )
				cInList += ","
			endif
			cInList += "'"+ aProdFor[nI] +"'"
		next nI

		cQuery := "SELECT DISTINCT "+ CEOL
		cQuery += "   A5.A5_PRODUTO, A5.A5_FORNECE, A5.A5_LOJA, "+ CEOL
		if lTemLT
			cQuery += "   A2.A2_X_LTIME, "+ CEOL
		endif
		if TCGetDB() == 'MSSQL'
			cQuery += "   AVG(DATEDIFF(day,CONVERT(DATETIME,D1.D1_DTDIGIT,112),CONVERT(DATETIME,COALESCE(C7.C7_EMISSAO,D1.D1_DTDIGIT),112))) PRAZOMEDIO "+ CEOL
		else
			cQuery += "   AVG(TO_DATE(D1.D1_DTDIGIT,'YYYYMMDD') - TO_DATE(COALESCE(C7.C7_EMISSAO,D1.D1_DTDIGIT),'YYYYMMDD')) PRAZOMEDIO "+ CEOL
		endif
		cQuery += "FROM "+ RetSqlName( 'SA5' ) +" A5 "+ CEOL
		cQuery += "INNER JOIN "+ RetSqlName( 'SA2' ) +" A2 "+ CEOL
		cQuery += " ON A2.A2_COD     = A5.A5_FORNECE "+ CEOL
		cQuery += "AND A2.A2_LOJA    = A5.A5_LOJA "+ CEOL
		cQuery += "AND A2.A2_MSBLQL  <> '1' "+ CEOL
		cQuery += "AND A2.D_E_L_E_T_ = ' ' "+ CEOL
		cQuery += "LEFT JOIN "+ RetSqlName( 'SD1' ) +" D1 "+ CEOL
		cQuery += " ON D1.D1_TIPO    = 'N' "+ CEOL
		cQuery += "AND D1.D1_COD     = A5.A5_PRODUTO "+ CEOL
		cQuery += "AND D1.D1_FORNECE = A5.A5_FORNECE "+ CEOL
		cQuery += "AND D1.D1_LOJA    = A5.A5_LOJA "+ CEOL
		cQuery += "AND D1.D_E_L_E_T_ = ' ' "+ CEOL
		cQuery += "LEFT JOIN "+ RetSqlName( 'SC7' ) +" C7 "+ CEOL
		cQuery += " ON C7.C7_FILIAL  = D1.D1_FILIAL "+ CEOL
		cQuery += "AND C7.C7_NUM     = D1.D1_PEDIDO "+ CEOL
		cQuery += "AND C7.C7_ITEM    = D1.D1_ITEMPC "+ CEOL
		cQuery += "AND C7.D_E_L_E_T_ = ' ' "+ CEOL
		cQuery += "WHERE A5.A5_PRODUTO IN ( "+ cInList +" ) "+ CEOL
		if ! Empty( cFornSM0 )
			cQuery += " AND A5.A5_FORNECE NOT IN ( "+ cFornSM0 +" ) "+ CEOL
		endif
		cQuery += "  AND A5.D_E_L_E_T_ = ' ' "+ CEOL
		cQuery += "GROUP BY A5.A5_PRODUTO, A5.A5_FORNECE, A5.A5_LOJA "
		if lTemLT
			cQuery += ", A2.A2_X_LTIME "
		endif

		DBUseArea( .T., 'TOPCONN', TcGenQry(,,cQuery), 'LOTFOR', .F., .T. )
		LOTFOR->( DbGoTop() )
		While ! LOTFOR->( EOF() )

			cProdAux := AllTrim( LOTFOR->A5_PRODUTO )
			aCandAux := {}
			HMGet( hFornLt, cProdAux, @aCandAux )
			if ValType( aCandAux ) != 'A'
				aCandAux := {}
			endif

			if lTemLT .and. LOTFOR->A2_X_LTIME > 0
				aAdd( aCandAux, { AllTrim(LOTFOR->A5_FORNECE), AllTrim(LOTFOR->A5_LOJA), LOTFOR->A2_X_LTIME, 0 } )
			else
				aAdd( aCandAux, { AllTrim(LOTFOR->A5_FORNECE), AllTrim(LOTFOR->A5_LOJA), LOTFOR->PRAZOMEDIO, 0 } )
			endif

			HMSet( hFornLt, cProdAux, aCandAux )

			LOTFOR->( DbSkip() )
		EndDo
		LOTFOR->( DBCloseArea() )

	next nIni

return Nil

/*/{Protheus.doc} fMonLotPrc
Executa em lote (paginado em blocos de ate 500 produtos) a consulta de preco de tabela vigente
(AIB/AIA), equivalente ao trecho nao-PA de priceSupplier, para todas as tuplas produto+fornecedor+loja
candidatas em hFornLt (Fase 3). Atualiza o 4o elemento de cada candidato (nPreco) em hFornLt quando
encontra preco vigente; tuplas sem preco de tabela permanecem com nPreco == 0 para tratamento posterior
pelo fallback em lote (fMonLotFb).
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 16/09/2026
@param aProdFor, array, codigos de produto do caminho em lote elegiveis a resolucao de fornecedor
@param hFornLt, object, hash cProduto -> array de candidatos { cFornece, cLoja, nPrazo, nPreco }, atualizado em lugar
/*/
static function fMonLotPrc( aProdFor, hFornLt )

	local nBloco   := 500 as numeric
	local nTotal   := Len( aProdFor ) as numeric
	local nIni     := 0 as numeric
	local nFim     := 0 as numeric
	local cInList  := "" as character
	local cQuery   := "" as character
	local nI       := 0 as numeric
	local nJ       := 0 as numeric
	local cChave   := "" as character
	local hAchado  := HMNew()
	local aCandAux := {} as array
	local lAchou   := .F. as logical

	for nIni := 1 to nTotal step nBloco

		nFim := nIni + nBloco - 1
		if nFim > nTotal
			nFim := nTotal
		endif

		cInList := ""
		for nI := nIni to nFim
			if ! Empty( cInList )
				cInList += ","
			endif
			cInList += "'"+ aProdFor[nI] +"'"
		next nI

		cQuery := "SELECT AIB.AIB_CODPRO, AIB.AIB_CODFOR, AIB.AIB_LOJFOR, AIB.AIB_PRCCOM "+ CEOL
		cQuery += "FROM "+ RetSqlName( "AIB" ) +" AIB "+ CEOL
		cQuery += "INNER JOIN "+ RetSqlName( 'AIA' ) +" AIA "+ CEOL
		cQuery += " ON AIA.AIA_FILIAL = '"+ FWxFIlial( 'AIA' ) +"' "+ CEOL
		cQuery += "AND AIA.AIA_CODFOR = AIB.AIB_CODFOR "+ CEOL
		cQuery += "AND AIA.AIA_LOJFOR = AIB.AIB_LOJFOR "+ CEOL
		cQuery += "AND AIA.AIA_CODTAB = AIB.AIB_CODTAB "+ CEOL
		cQuery += "AND '"+ DtoS(dDataBase) +"' >= AIA.AIA_DATDE "+ CEOL
		cQuery += "AND '"+ DtoS(dDataBase) +"' <= CASE WHEN AIA.AIA_DATATE = '"+ Space(8) +"' THEN '99999999' ELSE AIA.AIA_DATATE END "+ CEOL
		cQuery += "AND AIA.D_E_L_E_T_ = ' ' "+ CEOL
		cQuery += "WHERE AIB.AIB_FILIAL = '"+ FWxFilial( "AIB" ) +"' "+ CEOL
		cQuery += "  AND AIB.AIB_CODPRO IN ( "+ cInList +" ) "+ CEOL
		cQuery += "  AND AIB.AIB_DATVIG <= '"+ DtoS( dDataBase ) +"' "+ CEOL
		cQuery += "  AND AIB.D_E_L_E_T_ = ' ' "

		DBUseArea( .T., 'TOPCONN', TcGenQry(,,cQuery), 'LOTPRC', .F., .T. )
		LOTPRC->( DbGoTop() )
		While ! LOTPRC->( EOF() )

			cChave := AllTrim(LOTPRC->AIB_CODPRO) +"|"+ AllTrim(LOTPRC->AIB_CODFOR) +"|"+ AllTrim(LOTPRC->AIB_LOJFOR)
			lAchou := .F.
			HMGet( hAchado, cChave, @lAchou )

			if ! lAchou .and. LOTPRC->AIB_PRCCOM > 0

				aCandAux := {}
				HMGet( hFornLt, AllTrim(LOTPRC->AIB_CODPRO), @aCandAux )
				if ValType( aCandAux ) == 'A'
					for nJ := 1 to Len( aCandAux )
						if aCandAux[nJ][1] == AllTrim(LOTPRC->AIB_CODFOR) .and. aCandAux[nJ][2] == AllTrim(LOTPRC->AIB_LOJFOR)
							aCandAux[nJ][4] := LOTPRC->AIB_PRCCOM
							exit
						endif
					next nJ
					HMSet( hFornLt, AllTrim(LOTPRC->AIB_CODPRO), aCandAux )
				endif

				HMSet( hAchado, cChave, .T. )
			endif

			LOTPRC->( DbSkip() )
		EndDo
		LOTPRC->( DBCloseArea() )

	next nIni

return Nil

/*/{Protheus.doc} fMonLotFb
Executa em lote (paginado em blocos de ate 500 produtos) o fallback de preco para as tuplas
produto+fornecedor+loja que ficaram sem preco de tabela vigente apos fMonLotPrc (nPreco == 0 em
hFornLt) - equivalente a lastPrice/lastOC, escolhido por um unico parametro de configuracao
(aConfig[32]) lido uma vez antes do laco principal, exatamente como no caminho legado. So uma das
duas variantes roda por execucao. Este fallback responde pela maioria das tuplas em ambientes reais
(medido em mais de 80% - ver plano de performance de GMINDPRO), por isso faz parte do escopo
obrigatorio desta fase, nao um ajuste opcional.
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 16/09/2026
@param aProdFor, array, codigos de produto do caminho em lote elegiveis a resolucao de fornecedor
@param hFornLt, object, hash cProduto -> array de candidatos { cFornece, cLoja, nPrazo, nPreco }, atualizado em lugar
@param cOrigem, character, aConfig[32] - '2' usa lastOC (ultimo pedido de compra), senao usa lastPrice (ultima nota de entrada)
@param aFil, array, filiais consideradas (_aFil), usado por U_JSFILIAL para o fallback lastPrice
/*/
static function fMonLotFb( aProdFor, hFornLt, cOrigem, aFil )

	local nBloco    := 500 as numeric
	local aPendProd := {} as array
	local nI        := 0 as numeric
	local nJ        := 0 as numeric
	local aCandAux  := {} as array
	local lPend     := .F. as logical
	local cProdAux  := "" as character
	local nIni      := 0 as numeric
	local nFim      := 0 as numeric
	local nTotal    := 0 as numeric
	local cInList   := "" as character
	local cQuery    := "" as character

	// Identifica produtos com pelo menos uma tupla ainda sem preco resolvido (nPreco == 0)
	for nI := 1 to Len( aProdFor )
		cProdAux := aProdFor[nI]
		aCandAux := {}
		HMGet( hFornLt, cProdAux, @aCandAux )
		if ValType( aCandAux ) == 'A' .and. Len( aCandAux ) > 0
			lPend := .F.
			for nJ := 1 to Len( aCandAux )
				if aCandAux[nJ][4] == 0
					lPend := .T.
					exit
				endif
			next nJ
			if lPend
				aAdd( aPendProd, cProdAux )
			endif
		endif
	next nI

	if Len( aPendProd ) == 0
		return Nil
	endif

	nTotal := Len( aPendProd )

	if cOrigem == '2'

		// Fallback via ultimo pedido de compra (lastOC) - nao distingue fornecedor/loja, chave e so o produto
		for nIni := 1 to nTotal step nBloco

			nFim := nIni + nBloco - 1
			if nFim > nTotal
				nFim := nTotal
			endif

			cInList := ""
			for nI := nIni to nFim
				if ! Empty( cInList )
					cInList += ","
				endif
				cInList += "'"+ aPendProd[nI] +"'"
			next nI

			cQuery := "SELECT C7.C7_PRODUTO, C7.C7_TOTAL, C7.C7_QUANT "+ CEOL
			cQuery += "FROM "+ RetSqlName( 'SC7' ) +" C7 "+ CEOL
			cQuery += "INNER JOIN ( "+ CEOL
			cQuery += "    SELECT C7.C7_PRODUTO, MAX(C7.R_E_C_N_O_) R_E_C_N_O_ "+ CEOL
			cQuery += "    FROM "+ RetSqlName( 'SC7' ) +" C7 "+ CEOL
			cQuery += "    WHERE C7.C7_FILIAL = '"+ FWxFilial( 'SC7' ) +"' "+ CEOL
			cQuery += "      AND C7.C7_PRODUTO IN ( "+ cInList +" ) "+ CEOL
			cQuery += "      AND C7.D_E_L_E_T_ = ' ' "+ CEOL
			cQuery += "    GROUP BY C7.C7_PRODUTO "+ CEOL
			cQuery += ") ULT ON ULT.C7_PRODUTO = C7.C7_PRODUTO AND ULT.R_E_C_N_O_ = C7.R_E_C_N_O_ "

			DBUseArea( .T., 'TOPCONN', TcGenQry(,,cQuery), 'LOTFB', .F., .T. )
			LOTFB->( DbGoTop() )
			While ! LOTFB->( EOF() )

				cProdAux := AllTrim( LOTFB->C7_PRODUTO )
				if LOTFB->C7_QUANT != 0

					aCandAux := {}
					HMGet( hFornLt, cProdAux, @aCandAux )
					if ValType( aCandAux ) == 'A'
						for nJ := 1 to Len( aCandAux )
							if aCandAux[nJ][4] == 0
								aCandAux[nJ][4] := Round( LOTFB->C7_TOTAL / LOTFB->C7_QUANT, 2 )
							endif
						next nJ
						HMSet( hFornLt, cProdAux, aCandAux )
					endif

				endif

				LOTFB->( DbSkip() )
			EndDo
			LOTFB->( DBCloseArea() )

		next nIni

	else

		// Fallback via ultimo preco de compra (lastPrice) - por tupla produto+fornecedor+loja
		for nIni := 1 to nTotal step nBloco

			nFim := nIni + nBloco - 1
			if nFim > nTotal
				nFim := nTotal
			endif

			cInList := ""
			for nI := nIni to nFim
				if ! Empty( cInList )
					cInList += ","
				endif
				cInList += "'"+ aPendProd[nI] +"'"
			next nI

			cQuery := "SELECT D1.D1_COD, D1.D1_FORNECE, D1.D1_LOJA, D1.D1_TOTAL, D1.D1_DESC, D1.D1_QUANT "+ CEOL
			cQuery += "FROM "+ RetSqlName( 'SD1' ) +" D1 "+ CEOL
			cQuery += "INNER JOIN ( "+ CEOL
			cQuery += "    SELECT D1.D1_COD, D1.D1_FORNECE, D1.D1_LOJA, MAX(D1.R_E_C_N_O_) R_E_C_N_O_ "+ CEOL
			cQuery += "    FROM "+ RetSqlName( 'SD1' ) +" D1 "+ CEOL
			cQuery += "    WHERE D1.D1_FILIAL "+ U_JSFILIAL( 'SD1', aFil ) +" "+ CEOL
			cQuery += "      AND D1.D1_COD IN ( "+ cInList +" ) "+ CEOL
			cQuery += "      AND D1.D1_TIPO = 'N' "+ CEOL
			cQuery += "      AND D1.D_E_L_E_T_ = ' ' "+ CEOL
			cQuery += "    GROUP BY D1.D1_COD, D1.D1_FORNECE, D1.D1_LOJA "+ CEOL
			cQuery += ") ULT ON ULT.D1_COD = D1.D1_COD AND ULT.D1_FORNECE = D1.D1_FORNECE "+ CEOL
			cQuery += "                AND ULT.D1_LOJA = D1.D1_LOJA AND ULT.R_E_C_N_O_ = D1.R_E_C_N_O_ "

			DBUseArea( .T., 'TOPCONN', TcGenQry(,,cQuery), 'LOTFB', .F., .T. )
			LOTFB->( DbGoTop() )
			While ! LOTFB->( EOF() )

				cProdAux := AllTrim( LOTFB->D1_COD )
				if LOTFB->D1_QUANT != 0

					aCandAux := {}
					HMGet( hFornLt, cProdAux, @aCandAux )
					if ValType( aCandAux ) == 'A'
						for nJ := 1 to Len( aCandAux )
							if aCandAux[nJ][4] == 0 .and. aCandAux[nJ][1] == AllTrim(LOTFB->D1_FORNECE) .and. aCandAux[nJ][2] == AllTrim(LOTFB->D1_LOJA)
								aCandAux[nJ][4] := Round( ( LOTFB->D1_TOTAL - LOTFB->D1_DESC ) / LOTFB->D1_QUANT, 2 )
							endif
						next nJ
						HMSet( hFornLt, cProdAux, aCandAux )
					endif

				endif

				LOTFB->( DbSkip() )
			EndDo
			LOTFB->( DBCloseArea() )

		next nIni

	endif

return Nil

/*/{Protheus.doc} wfStruct
Função que valida se a estrutura de workflow está preparada para envio de e-mails
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 1/2/2025
@return array, aReturn
/*/
static function wfStruct()
	
	local lSuccess := .T. as logical
	local oFile    as object
	local cPath    := "/workflow/"
	local cFileWF  := "painel_compras_ruptura_v01.html"
	local cWF      := "" as character

	lSuccess := File( cPath + cFileWF )
	if ! lSuccess
		cWF := U_RuptWF()
		oFile := FWFileWriter():New( cPath + cFileWF )
		if oFile:Create()
			oFile:Write( cWF )
			oFile:Close()
		endif
	endif

return { lSuccess, iif( lSuccess, cPath + cFileWF, "" ) }

/*/{Protheus.doc} fCalNec
FUnção que calcula a necessidade de compra para o produto com base na fórmula definida
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 11/04/2024
@param aInfPrd, array, vetor com informações sobre o produto
@param cPerfil, character, ID do perfil de compra setado pelo usuário na rotina de análise
@return numeric, nQtdCom
/*/
Static Function fCalNec( aInfPrd, cPerfil, lSkipLot )

	local lPriLE    := aConfig[19] == 'S'
	local cFormula  := "" as character
	local nCalAux   := 0 as numeric
	default lSkipLot := .F.
	Private nQtdCom := 0
	Private nDias   := 0
	Private nLdTime := 0
	Private nPrjEst := 0
	Private nConMed := 0
	Private nLotMin := 0
	Private nQtdEmb := 0
	Private nLotEco := 0 as numeric
	Private nEstSeg := 0 as numeric
	Private nQtdEst := 0 as numeric
	Private nQtdEmp := 0 as numeric
	Private nQtdPed := 0 as numeric
	Private nQtdSol := 0 as numeric
	Private nQtdPrd := 0 as numeric
	
	nDias   := aInfPrd[1]
	nLdTime := aInfPrd[2]
	nPrjEst := aInfPrd[3]
	nConMed := aInfPrd[4]
	nLotMin := aInfPrd[5]
	nQtdEmb := aInfPrd[6]
	nLotEco := aInfPrd[7]
	nEstSeg := aInfPrd[8]
	nQtdEst := aInfPrd[9]		// Qtde em estoque
	nQtdEmp := aInfPrd[10]		// Quantidade empenhada
	nQtdPed := aInfPrd[11]		// Quantidade em pedido de compra não atendido
	nQtdSol := aInfPrd[12]		// Quantidade em solicitação de compra
	nQtdPrd := aInfPrd[13]		// Quantidade em PA (em processo de produção)

	// Valida existência da fórmula
	// Fase 1 (item 2): cache da formula por cPerfil, evitando releitura repetida via RetField
	if ValType( hFormula ) != 'O'
		hFormula := HMNew()
	endif
	cFormula := ""
	HMGet( hFormula, cPerfil, @cFormula )
	if Empty( cFormula )
		// Fórmula do perfil no cadastro de perfis de cálculo (PNC_PERFIL), lida uma única vez por perfil
		cFormula := U_JSPFLFRM( cPerfil )
		HMSet( hFormula, cPerfil, cFormula )
	endif
	if Empty( cFormula )
		nQtdCom := 0
		Return nQtdCom
	endif

	// Realiza análise de critérios de compras conforme configurações
	nCalAux := Round( &( fLoadCri( cFormula, .T. ) ),0)
	if nCalAux < 0
		nCalAux := 0
	endif
	nQtdCom += nCalAux	// (( nDias + nLdTime ) - nPrjEst ) * nConMed

	// Quando lSkipLot for .T., devolve a necessidade bruta (ja zerada-se-negativa) sem ajuste de lote -
	// usado por fLoadInf/fGrpCalNec para consolidar multiplas filiais antes de aplicar o lote uma unica vez
	if lSkipLot
		Return ( nQtdCom )
	endif

	// Aplica os ajustes de lote: lote mínimo, lote econômico (quando priorizado) e múltiplo de embalagem
	nQtdCom := U_JSAPLLOT( nQtdCom, nLotMin, nLotEco, nQtdEmb, lPriLE )

Return ( nQtdCom )

/*/{Protheus.doc} JSCALNEC
Wrapper público do cálculo de necessidade de compra (fCalNec) para uso pelo motor de análise
reversa de estruturas (U_JSREVEST). Pré-condição: deve ser chamado dentro da pilha de execução
de U_GMINDPRO ou da tela U_GMPAICOM, pois o cálculo depende da variável Private aConfig.
@type function
@version 20.0002
@author Jean Carlos Pandolfo Saggin
@since 09/07/2026
@param aInfPrd, array, vetor com informações sobre o produto (mesmo layout do fCalNec)
@param cPerfil, character, ID do perfil de cálculo
@return numeric, nQtdCom - necessidade de compra calculada
/*/
user function JSCALNEC( aInfPrd, cPerfil )
return fCalNec( aInfPrd, cPerfil )

/*/{Protheus.doc} fGrpCalNec
Calcula a necessidade de compra consolidada de um produto entre todas as filiais selecionadas
(aConfig[33]/MODNEC): modo '1' (Individual por Filial, default) soma as necessidades brutas ja
calculadas por filial em _aProdFil (fLoadInf grava com lSkipLot=.T., sem ajuste de lote ainda) e
aplica U_JSAPLLOT uma unica vez sobre a soma; modo '2' (Pool/Consolidado) soma estoque, empenho,
pedido, solicitacao, producao e consumo medio de todas as filiais antes de calcular, e chama
fCalNec uma unica vez sobre o total agrupado - com o estoque minimo consolidado da grid (mmSomaOri:
indicador de cada filial somado, cadastro do produto compartilhado uma vez so). Em ambos os modos, distribui o resultado final de
volta em _aProdFil[...][nPosNec] (proporcionalmente, ajustando a maior fatia para a soma bater
exatamente), para que a tela "Qtde x Filial" (PCOMPRE) e o carrinho (aCarFil) permanecam
consistentes com o total mostrado na grid principal. Quando o produto so existe em 1 filial
selecionada, o resultado e identico ao calculo direto de fCalNec (nenhuma mudanca de comportamento
fora do cenario multi-filial).
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 04/08/2026
@param cProduto, character, ID do produto
@return numeric, nQtdGrp - necessidade de compra consolidada do produto
/*/
Static Function fGrpCalNec( cProduto )

	local aIdx      := {} as array
	local nX        := 0  as numeric
	local nQtdGrp   := 0  as numeric
	local nSoma     := 0  as numeric
	local aInfPrd   := {} as array
	local aPeso     := {} as array
	local nSomaPes  := 0  as numeric
	local aParte    := {} as array
	local nMaior    := 0  as numeric
	local nQtdAtual := 0  as numeric
	local nPrjEst   := 0  as numeric
	local nEmE      := 0  as numeric
	local nVen      := 0  as numeric
	local nQtd      := 0  as numeric
	local nSol      := 0  as numeric
	local nOrd      := 0  as numeric
	local nCon      := 0  as numeric
	local nEstMin   := 0  as numeric

	// Localiza todas as linhas de _aProdFil do produto (ignora analise reversa, origem 'E')
	for nX := 1 to len( _aProdFil )
		if _aProdFil[nX][nPosPrd] == cProduto .and. _aProdFil[nX][nPosOri] != 'E'
			aAdd( aIdx, nX )
		endif
	next nX

	if len( aIdx ) == 0
		return 0
	endif

	if aConfig[33] == '2'		// Pool/Consolidado

		for nX := 1 to len( aIdx )
			nEmE += _aProdFil[ aIdx[nX] ][nPosEmE]
			nVen += _aProdFil[ aIdx[nX] ][nPosVen]
			nQtd += _aProdFil[ aIdx[nX] ][nPosQtd]
			nSol += _aProdFil[ aIdx[nX] ][nPosSol]
			nOrd += _aProdFil[ aIdx[nX] ][nPosOrd]
			nCon += _aProdFil[ aIdx[nX] ][nPosCon]
		next nX
		if nCon == 0
			nCon := 0.0001		// protege contra divisao por zero, mesmo guard usado no calculo original
		endif
		// Estoque mínimo do grupo: mesma consolidação da coluna da grid (cada registro de origem uma única vez)
		nEstMin := mmSomaOri( aIdx, nPosEMi )

		nQtdAtual := nEmE - iif( aConfig[24] == 'S', nVen, 0 )
		nPrjEst   := Round( ( nQtdAtual - nEstMin + nQtd ) / nCon, 0 )
		if nPrjEst > 999
			nPrjEst := 999
		elseif nPrjEst < 0
			nPrjEst := 0
		endif

		aInfPrd := { nSpinBx /*nDias*/,;
					 _aProdFil[ aIdx[1] ][nPosLdT],;
					 nPrjEst,;
					 nCon,;
					 _aProdFil[ aIdx[1] ][nPosLtM],;
					 _aProdFil[ aIdx[1] ][nPosQtE],;
					 _aProdFil[ aIdx[1] ][nPosLtE],;
					 nEstMin,;
					 nEmE,;
					 nVen,;
					 nQtd,;
					 nSol,;
					 nOrd }

		nQtdGrp := fCalNec( aInfPrd, cPerfil )

		for nX := 1 to len( aIdx )
			aAdd( aPeso, _aProdFil[ aIdx[nX] ][nPosCon] )
		next nX

	else		// Individual por Filial (default)

		for nX := 1 to len( aIdx )
			nSoma += _aProdFil[ aIdx[nX] ][nPosNec]
		next nX

		nQtdGrp := U_JSAPLLOT( nSoma, _aProdFil[ aIdx[1] ][nPosLtM], _aProdFil[ aIdx[1] ][nPosLtE],;
								 _aProdFil[ aIdx[1] ][nPosQtE], aConfig[19] == 'S' )

		for nX := 1 to len( aIdx )
			aAdd( aPeso, _aProdFil[ aIdx[nX] ][nPosNec] )
		next nX

	endif

	// Distribui o resultado final de volta em _aProdFil, proporcionalmente ao peso de cada filial -
	// filial com peso zero (sem consumo/necessidade propria) NUNCA recebe fatia, nem proporcional nem
	// o residuo de arredondamento da "maior fatia" abaixo - garante 0 exato (nunca 0.01 residual) para
	// a filial que nao contribuiu em nada para a necessidade consolidada do produto
	for nX := 1 to len( aPeso )
		nSomaPes += aPeso[nX]
	next nX

	for nX := 1 to len( aIdx )
		if aPeso[nX] == 0
			aAdd( aParte, 0 )
		else
			aAdd( aParte, Round( nQtdGrp * aPeso[nX] / nSomaPes, 2 ) )
		endif
	next nX

	// Ajusta a maior fatia para a soma das partes bater exatamente com nQtdGrp (sem deriva de
	// arredondamento) - so considera filiais de peso positivo como candidatas a receber o residuo
	nSoma := 0
	for nX := 1 to len( aParte )
		nSoma += aParte[nX]
	next nX
	for nX := 1 to len( aParte )
		if aPeso[nX] > 0 .and. ( nMaior == 0 .or. aParte[nX] > aParte[nMaior] )
			nMaior := nX
		endif
	next nX
	if nMaior > 0
		aParte[nMaior] += ( nQtdGrp - nSoma )
	endif

	for nX := 1 to len( aIdx )
		_aProdFil[ aIdx[nX] ][nPosNec] := aParte[nX]
	next nX

Return ( nQtdGrp )

/*/{Protheus.doc} JSFRMTXT
Devolve a fórmula do perfil de cálculo em formato legível (descrições) ou como expressão
avaliável (variáveis), para uso da tela Sequência de Cálculo (U_JSSEQCAL).
A fórmula vem do cadastro de perfis de cálculo (U_JSPFLFRM, tabela interna PNC_PERFIL).
@type function
@version 20.0002
@author Jean Carlos Pandolfo Saggin
@since 09/07/2026
@param cPerfilId, character, ID do perfil de cálculo
@param lVar, logical, .T. devolve a expressão com variáveis; .F. devolve o texto com descrições
@return character, cFormTxt
/*/
user function JSFRMTXT( cPerfilId, lVar )

	local cFormTxt := "" as character
	local cFormula := "" as character

	default cPerfilId := ""
	default lVar      := .F.

	cFormula := U_JSPFLFRM( cPerfilId )
	if ! Empty( cFormula )
		cFormTxt := fLoadCri( cFormula, lVar )
	endif

return cFormTxt

/*/{Protheus.doc} fLoadCri
Função de leitura e interpretação da fórmula de cálculo de necessidade de compra
@type function
@version 1.0	
@author Jean Carlos Pandolfo Saggin	
@since 11/04/2024
@param cCodCri, character, formula existente
@return character, cReturn
/*/
Static Function fLoadCri( cCodCri, lVar, cCboVar )
	
	Local cRet   := ""
	Local aItens := ""
	Local aVar   := {}
	Local nX     := 0
	
	Default cCodCri := ""
	Default lVar    := .F.		// Indica se o retorno deve ser da variável ou da descrição dela .T.=Variável .F.=Descrição
	
	// Verifica se for visualização, alteração ou exclusão
	if ! Empty( cCodCri )
		
		aItens := StrTokArr( AllTrim( cCodCri ), CSEPARA )
		aVar   := fGetVar(2, @cCboVar )
		
		if Len( aItens ) > 0
			cRet := ""
			For nX := 1 to Len( aItens )
				cRet += iif( aScan( aVar, {|y| y[2] == AllTrim( aItens[nX] ) } ) > 0, aVar[aScan( aVar, {|y| y[2] == AllTrim( aItens[nX] ) } )][iif( lVar, 02, 01)], aItens[nX] ) +' '
			Next nX
		EndIf
		
    Else // É Inclusão
		cRet := Space( 200 )
	EndIf
	
Return ( cRet )

/*
+-----------------+-------------------------+---------------------------------+-------------------+
| Fonte: GMPAICOM | Funcao:  fGetVar        | Autor: Jean Carlos P. Saggin    |  Data: 26.07.2019 |
+-----------------+-------------------------+---------------------------------+-------------------+
| Descricao: Função que retorna as variáveis que poderão ser utilizadas na composição da fórmula  |
|            de cálculo das necessidades de compra                                                |
+-------------------------------------------------------------------------------------------------+
| Parametros recebidos: nOpc ( 1=Conteúdo Combo ou 2=Variáveis Disponíveis )                      |
+-------------------------------------------------------------------------------------------------+
| Retorno da funcao: bRet                                                                         |
| O retorno da função deverá ser dinâmico de acordo com o parâmetro recebido 1=Conteúdo Combo ou  |
| 2=Variáveis Disponíveis                                                                         |
+-------------------------------------------------------------------------------------------------+  
*/
Static Function fGetVar( nOpc, cCboVar )
	
	Local aVar := {}
	Local aCbo := {}
	Local bRet := Nil
	 
	// Variáveis definidas junto do cadastro de perfis de cálculo (U_JSPFLVAR): { descrição, variável }
	aEval( U_JSPFLVAR(), {|x| aAdd( aVar, { x[1], x[2] } ) } )
	
	aSort( aVar,,, { |x,y| x[01] < y[01] } )
	aEval( aVar,{ |x| aAdd( aCbo, x[1] ) } )
	
	// Retorna a estrutura do conteúdo de acordo com a necessidade
	if nOpc == 1
		cCboVar := aCbo[01]
		bRet    := aCbo
	Else
		bRet := aVar
	EndIf
	
Return ( bRet )

/*/{Protheus.doc} fCarCom
Função referente ao carrinho de compra com o fornecedor
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@param cFor, character, ID do fornecedor
@param cLoj, character, Loja do fornecedor
@since 7/30/2019
/*/
Static Function fCarCom( cFor, cLoj, lRecalc )
	
	Local oCboFrt
	Local oContat 
	Local oGetCon
	Local oGetDes
	local oGetCom as object
	Local oGetEmi
	Local oGetFor
	Local oGetLoj
	Local oGetMai
	Local oLbCont
	Local oLblEmi
	Local oLblFor 
	Local nX        := 0
	Local cTitulo   := ""
	Local lOk       := .F.
	local aCarrinho := {} as array
	local oGetFre   as object
	local oPerFre   as object
	local lUsaFrete := X3Uso( GetSX3Cache( 'C7_VALFRE', 'X3_USADO' ) )
	local oTransp   as object
	local oTransLj  as object
	local oDescTran as object
	local oDescont  as object
	local cDescTran := Space( TAMSX3( 'A4_NOME' )[1] )
	local nCol      := 0 as numeric
	local nLin      := 0 as numeric
	local aSize     := MsAdvSize()
	local nHor      := (aSize[5]/2)*0.8
	local nVer      := (aSize[6]/2)*0.8
	local lUsaTrans := .F. as logical
	local bValid    := {|| .T. }
	local aButtons  := {} as array
	local bCancel   := {|| oDlgCar:End() }
	local oCbo      as object
	local aCbo      := {} as array  
	local cFil      := "" as character
	local bOk       := {|| Processa( { || lOk := fGrvPed( oCbo, aCbo, SubStr(cCbo,1,len(cFilAnt)), cFor, cLoj ),; 
							iif( lOk, oDlgCar:End(), Nil ) }, 'Aguarde!','Incluindo '+ iif( _cPedSol == '1', 'pedido', 'solicitação' ) +' de compra...' ) }
	local bInit     := {|| EnchoiceBar( oDlgCar, bOk, bCancel,, aButtons ), fChgCar(), iif( lRecalc, oDlgCar:End(), Nil ) }
	local nWidth    := 0 as numeric
	local cPicTransp := "" as character
	local cPicName   := "" as character
	local oBtnObs    as object
	local oBtnDel    as object
	local cPEPNC10   := Space( TAMSX3('C7_COND')[1] )
	
	Private nDescont := 0 as numeric
	Private oTot1UN   as object
	Private oTot2UN   as object
	Private cCbo    := "" as character
	Private lPrice  := .T. as logical
	Private oTotal  as object
	Private cTransp := "" as character
	Private cTransLj := "" as character
	Private nTotPed := 0 as numeric
	Private dGetEmi := Date()
	Private cGetLoj := cLoj
	Private cGetFor := cFor
	Private cContat := Space( TAMSX3( 'C7_CONTATO' )[01] )
	Private cGetMai := Space( TAMSX3( 'A2_EMAIL'   )[01] )
	Private cGetCon := Space( TAMSX3( 'C7_COND'    )[01] )
	Private cGetDes := Space( TAMSX3( 'E4_DESCRI'  )[01] )
	Private cGetCom := Space( TAMSX3( 'Y1_COD'     )[1] )
	Private oBrwCar := Nil
	Private oLblMai := Nil
	Private oLblNum	:= Nil
	Private oLblCnd := Nil
	Private oDlgCar := Nil 
	Private nPerFre := 0 as numeric
	Private cCboFrt := 'C'
	Private nGetFre := 0 as numeric
	Private nTot1UN := 0 as numeric
	Private nTot2UN := 0 as numeric
	
	default lRecalc := .F.

	// Seta um hot key no Ctrl + R
	SetKey( K_CTRL_R, {|| fReplica( aCbo, cCbo ) } )

	// Adiciona as diferentes filiais ao combo
	if len( aCarFil ) > 0
		for nX := 1 to len( aCarFil )
			cFil := aCarFil[nX][len( aCarFil[nX])]
			if aScan( aCbo, {|y| SubStr(y,1,len(cFilAnt)) == cFil } ) == 0
				aAdd( aCbo, cFil+'='+ fName(cFil) )
			endif
		next nX
	else
		if ! lRecalc
			MsgStop( "Vetor aCarFil que controla carrinho de compras por filial está corrompido!",'A T E N Ç Ã O !' )
		endif
		Return ( Nil )
	endif
	cCbo := SubStr(aCbo[1],1,len(cFilAnt))

	cGetCon := RetField( 'SA2', 1, xFilial( 'SA2' ) + cGetFor + cGetLoj, 'A2_COND' )
	cGetMai := RetField( 'SA2', 1, xFilial( 'SA2' ) + cGetFor + cGetLoj, 'A2_EMAIL' )
	cContat := RetField( 'SA2', 1, xFilial( 'SA2' ) + cGetFor + cGetLoj, 'A2_CONTATO' )

	// Ponto de Entrada para customização da condição de pagamento
	if ExistBlock( 'PEPNC10' )
		cPEPNC10 := ExecBlock( 'PEPNC10', .F., .F., {cGetCon, cGetFor, cGetLoj, aCarFil, aHeaCar} )
		if ValType( cPEPNC10 ) == 'C' .and. ! Empty( cPEPNC10 )
			cGetCon := cPEPNC10
		endif
	endif
	
	cGetDes := RetField( 'SE4', 1, xFilial( 'SE4' ) + cGetCon, 'E4_DESCRI' )
	cTitulo := "CARRINHO DE COMPRAS" + iif( !Empty( cGetFor ), " - " + AllTrim( RetField( 'SA2', 1, xFilial( 'SA2' ) + cGetFor + cGetLoj, 'A2_NOME' ) ), '' )    
	// Compra multi-filial com entrega centralizada (MV_X_PNC23): todo o carrinho é entregue na filial corrente
	if entCent()
		cTitulo += " - Entrega centralizada na filial "+ AllTrim( cFilAnt )
	endif
	
	if cCboFrt == 'C'		// Transportadora
		lUsaTrans  := SC7->( FieldPos( 'C7_X_TRANS' ) ) > 0 .and. X3Uso( GetSX3Cache( 'C7_X_TRANS', 'X3_USADO' ) )
		cTransp    := RetField( 'SA2', 1, xFilial( 'SA2' ) + cGetFor + cGetLoj, 'A2_TRANSP' )
		cPicTransp := PesqPict( 'SC7', 'C7_X_TRANS' )
		cPicName   := PesqPict( 'SA4', 'A4_NREDUZ' )
	else						// Fornecedor
		cPicTransp := PesqPict( 'SC7', 'C7_TRANSP' )
		lUsaTrans  := SC7->( FieldPos( 'C7_TRANSP' ) ) > 0 .and. SC7->( FieldPos( 'C7_TRANSLJ' ) ) > 0
		cTransp    := Space( iif( SC7->( FieldPos( 'C7_TRANSP' ) ) > 0, TAMSX3( 'C7_TRANSP' )[1], TAMSX3( 'A2_COD' )[1] ) )
		cTransLj   := Space( iif( SC7->( FieldPos( 'C7_TRANSLJ' ) ) > 0, TAMSX3( 'C7_TRANSLJ' )[1], TAMSX3( 'C7_TRANSLJ' )[1] ) )
		cPicName   := PesqPict( 'SA2', 'A2_NREDUZ' )
	endif
	
	// Verifica os itens do carrinho que pertencem ao fornecedor em questão
	aCarrinho := getCarrinho( cGetFor, cGetLoj, cCbo, aHeaCar ) 
	
	// Ordena os produtos do carrinho por nome do produto
	aSort( aCarrinho,,,{|x,y| x[carPos('C7_DESCRI')] < y[carPos('C7_DESCRI')] } )	

	// Dialog do carrinho de compras
	nWidth := (aSize[5]/2)*0.7
	oDlgCar := TDialog():New( 0, 0, aSize[6]*0.8, aSize[5]*0.8,cTitulo,,,,,CLR_BLACK,CLR_WHITE,,,.T.)
    
	nCol := 6
	nLin := 36
	@ nLin, nCol SAY oLblFil PROMPT "Filial:"                SIZE nWidth*0.19, 007 OF oDlgCar COLORS 0, 16777215 PIXEL
	nCol += nWidth*0.2
    @ nLin, nCol SAY oLblEmi PROMPT "Dt. Emissão:"           SIZE nWidth*0.13, 007 OF oDlgCar COLORS 0, 16777215 PIXEL
	nCol += nWidth*0.14

	if _cPedSol == '1'	// Exibe dados de fornecedor apenas quando for pedido
		@ nLin, nCol SAY oLblFor PROMPT "Fornecedor:"            SIZE nWidth*0.14, 007 OF oDlgCar COLORS 0, 16777215 PIXEL
		nCol += nWidth*0.15
		@ nLin, nCol SAY oLblMai PROMPT "E-mail Forn."           SIZE nWidth*0.16, 007 OF oDlgCar COLORS 0, 16777215 PIXEL
		nCol += nWidth*0.17
		@ nLin, nCol SAY oLbCont PROMPT "Contato:"               SIZE nWidth*0.08, 007 OF oDlgCar COLORS 0, 16777215 PIXEL
		nCol += nWidth*0.09
		@ nLin, nCol SAY oLblCnd PROMPT "Condição de Pagamento:" SIZE nWidth*0.24, 007 OF oDlgCar COLORS 0, 16777215 PIXEL
		nCol += nWidth*0.25
	elseif _cPedSol == '2'	// Solicitação
		@ nLin, nCol SAY oLblFor PROMPT "Comprador:"            SIZE nWidth*0.08, 007 OF oDlgCar COLORS 0, 16777215 PIXEL
		nCol += nWidth*0.09
	endif

	nCol := 6
	nLin := 44
	oCbo := TComboBox():New(nLin,nCol,{|u|if(PCount()>0,cCbo:=u,cCbo)}, aCbo,nWidth*0.19,13,oDlgCar,,;
			{||alterFil( oBrwCar, cCbo, cGetFor, cGetLoj ),fChgCar()},,,,.T.,,,,,,,,,'cCbo')
	nCol += nWidth*0.20
    @ nLin, nCol MSGET oGetEmi VAR dGetEmi SIZE nWidth*0.13, 011 OF oDlgCar COLORS 0, 16777215 WHEN .T. PIXEL
	nCol += nWidth*0.14

	if _cPedSol == '1'		// Quando pedido de compra, exibe dados de fornecedor
		@ nLin, nCol MSGET oGetFor VAR cGetFor SIZE nWidth*0.09, 011 OF oDlgCar COLORS 0, 16777215 VALID fValFor() WHEN .T. F3 "SA2" PIXEL
		oGetFor:bChange := {|| cGetCon := RetField( 'SA2', 1, xFilial( 'SA2' ) + cGetFor + cGetLoj, 'A2_COND' ),;
							cGetDes := RetField( 'SE4', 1, xFilial( 'SE4' ) + cGetCon, 'E4_DESCRI' ),;
							cGetMai := RetField( 'SA2', 1, xFilial( 'SA2' ) + cGetFor + cGetLoj, 'A2_EMAIL' ),;
							cContat := RetField( 'SA2', 1, xFilial( 'SA2' ) + cGetFor + cGetLoj, 'A2_CONTATO' ),;
						peForCar( @cGetCon, @cGetDes, cGetFor, cGetLoj ),;
							oGetCon:CtrlRefresh(),;
							oGetDes:CtrlRefresh(),;
							oGetMai:CtrlRefresh(),;
							oContat:CtrlRefresh() }
		nCol += nWidth*0.1
		@ nLin, nCol MSGET oGetLoj VAR cGetLoj SIZE nWidth*0.04, 011 OF oDlgCar COLORS 0, 16777215 VALID fValFor() PIXEL
		nCol += nWidth*0.05
		@ nLin, nCol MSGET oGetMai VAR cGetMai SIZE nWidth*0.16, 011 OF oDlgCar COLORS 0, 16777215 VALID fMailFor() WHEN .T. PIXEL
		nCol += nWidth*0.17
		@ nLin, nCol MSGET oContat VAR cContat SIZE nWidth*0.08, 011 OF oDlgCar COLORS 0, 16777215 VALID fContFor() WHEN .T. PIXEL
		nCol += nWidth*0.09
		@ nLin, nCol MSGET oGetCon VAR cGetCon SIZE nWidth*0.04, 011 OF oDlgCar COLORS 0, 16777215 VALID fValCon() WHEN .T. F3 "SE4" PIXEL
		nCol += nWidth*0.05
		@ nLin, nCol MSGET oGetDes VAR cGetDes SIZE nWidth*0.19, 011 OF oDlgCar COLORS 0, 16777215 WHEN .F. PIXEL
	elseif _cPedSol == '2'		// Solicitação de Compra
		@ nLin, nCol MSGET oGetCom VAR cGetCom SIZE nWidth*0.08, 011 OF oDlgCar COLORS 0, 16777215 VALID Vazio() .or. ExistCpo( "SY1", cGetCom ) F3 "SY1" PIXEL
		nCol += nWidth*0.09
	endif

	nLin := 58
	// GD_DELETE removido: a exclusao nativa do MsNewGetDados so tirava a linha visualmente sem
	// atualizar aCarFil/aCarCom nem a grid principal (o item reaparecia ao trocar de filial ou
	// reabrir o carrinho) - a remocao agora e feita exclusivamente pelo botao oBtnDel (delItCar)
	oBrwCar := MsNewGetDados():New( nLin, 004, nVer-40, iif( _cPedSol == '1' .and. carPos('C7OBSM') > 0, nHor-24, nHor-04 ),;
			 GD_UPDATE, "AllwaysTrue", "AllwaysTrue", "", aAltCar,, Len( aCarrinho ), "U_FMANCAR", "", "AllwaysTrue", oDlgCar, aHeaCar, aCarrinho )

	// Quando pedido de compra, exibe botão para observações
	if _cPedSol == '1' .and. carPos('C7OBSM') > 0
		nLin := 78
		oBtnObs := TBitmap():New( nLin, nHor-22, nLin+20, nHor-2, "painel_tag008.png", Nil, .T., oDlgCar,;
        {|| putObs(oBrwCar, SubStr(cCbo,1,len(cFilAnt)),; 
		FWInputBox( 'Obs. de '+ AllTrim( oBrwCar:aCols[oBrwCar:nAt][carPos('C7_DESCRI')] ) +':',; 
			aCarFil[aScan(aCarFil,{|x| x[len(x)] == cCbo .and. x[carPos('C7_PRODUTO')] == oBrwCar:aCols[oBrwCar:nAt][carPos('C7_PRODUTO')] })][carPos('C7OBSM')] )),;
			oBrwCar:oBrowse:Refresh(),;
			oDlgCar:Refresh() },; 
		nil, .F., .F., nil, nil, .F., nil, .T., nil, .F.)
	endif

	// Botão para remover o item posicionado do carrinho, na filial selecionada no combo - fica
	// logo abaixo do botão de observação quando ele existe, ou na mesma posição quando não (ex.:
	// solicitação de compra), garantindo que a remoção continue disponível em ambos os contextos
	if _cPedSol == '1' .and. carPos('C7OBSM') > 0
		nLin := 78+24
	else
		nLin := 78
	endif
	oBtnDel := TBitmap():New( nLin, nHor-22, nLin+20, nHor-2, "painel_tag009.png", Nil, .T., oDlgCar,;
		{|| delItCar( oBrwCar, cCbo, cGetFor, cGetLoj ) },;
		nil, .F., .F., nil, nil, .F., nil, .T., nil, .F.)

	nCol := 6
	nLin := nVer - 30

	if _cPedSol == '1'		// Quando fechamento for com pedido de compra, exibe campos de frete

		oCboFrt := TComboBox():New( nLin, nCol,{|u|if(PCount()>0,cCboFrt:=u,cCboFrt)}, {"C=CIF","F=FOB","S=Sem Frete"},50,14,oDlgCar,,{|| cCboFrt := SubStr( cCboFrt,1,1 ),;
																																		fchgObjFr( oTransp, cCboFrt, @cDescTran, oDescTran ),;
																																		fChgCar() },,,,.T.,,,,,,,,,'cCboFrt', 'Tp.Frete', 1)

		nCol += 60
		if lUsaFrete		// Verifica se o campo do valor do frete está em uso no ambiente do cliente
			oGetFre := TGet():New( nLin, nCol,{|u|if(PCount()==0,nGetFre,nGetFre:=u)},oDlgCar,60,011,PesqPict( 'SC7', 'C7_VALFRE' ),,0,,,.F.,,.T.,,.F.,,.F.,.F.,,.F.,.F.,,'nGetFre',,,,.T.,.F.,,'Valor Frete',1 )
			oGetFre:bChange := {|| lPrice := .T., fChgCar() }
			oGetFre:bWhen := {|| SubStr(cCboFrt,1,1) $ 'C|F' }
			nCol += 70

			oPerFre := TGet():New( nLin, nCol,{|u|if(PCount()==0,nPerFre,nPerFre:=u)},oDlgCar,30,011,"@E 999.99",,0,,,.F.,,.T.,,.F.,,.F.,.F.,,.F.,.F.,,'nPerFre',,,,.T.,.F.,,'% Frete',1 )
			oPerFre:bChange := {|| lPrice := .F., fChgCar() }
			oPerFre:bWhen := {|| SubStr(cCboFrt,1,1) $ 'C|F' }
			nCol += 40
		endif 

		if lUsaTrans

			oTransp := TGet():New( nLin, nCol, {|u| if( PCount()==0,cTransp,cTransp:=u ) }, oDlgCar, 040, 011, cPicTransp,,0,,,.F.,,.T.,,.F.,,.F.,.F.,,.F.,.F.,,'cTransp',,,,.T.,.F.,,'Transp.',1 )
			oTransp:cF3 := iif( cCboFrt == 'C', 'SA4', 'SA2')
			if cCboFrt == 'C'		// Transportadora 
				oTransp:bChange := {|| cDescTran := RetField( 'SA4', 1, FWxFilial( 'SA4' ) + cTransp, 'A4_NREDUZ' ) }
			else						// Fornecedor
				oTransp:bChange := {|| cDescTran := RetField( 'SA2', 1, FWxFilial( 'SA2' ) + cTransp + AllTrim(cTransLj), 'A2_NREDUZ' ) }
			endif
			oTransp:bValid := {|| Empty( cTransp ) .or. ExistCpo( iif( cCboFrt == 'C', 'SA4', 'SA2'), cTransp + iif( cCboFrt == 'F', AllTrim(cTransLj), '' ) ) }
			oTransp:bWhen  := {|| ( SubStr(cCboFrt,1,1) == 'C' .and. X3Uso(GetSX3Cache('C7_X_TRANS','X3_USADO')) ) .or. ( SubStr(cCboFrt,1,1) == 'F' .and. X3Uso(GetSX3Cache('C7_TRANSP','X3_USADO')) ) }
			nCol += 45
			
			// Loja da transportadora quando frete FOB
			oTransLj         := TGet():New( nLin, nCol, {|u| if( PCount()==0,cTransLj,cTransLj:=u ) }, oDlgCar, 020, 011, GetSX3Cache( 'C7_TRANSLJ', 'X3_PICTURE' ),,0,,,.F.,,.T.,,.F.,,.F.,.F.,,.F.,.F.,,'cTransLj',,,,.T.,.F.,,'Loja',1 )
			oTransLj:bChange := {|| cDescTran := RetField( 'SA2', 1, FWxFilial( 'SA2' ) + cTransp + AllTrim(cTransLj), 'A2_NREDUZ' ) }
			oTransLj:bValid  := {|| (Empty( cTransp ) .and. Empty( cTransLj )) .or. ExistCpo( 'SA2', cTransp + AllTrim(cTransLj) ) }
			oTransLj:bWhen   := {|| cCboFrt == 'F' .and. X3Uso(GetSX3Cache('C7_TRANSLJ','X3_USADO')) }
			nCol += 25

			oDescTran := TGet():New( nLin, nCol, {|u| if( PCount()==0,cDescTran,cDescTran:=u ) }, oDlgCar, 080, 011, cPicName,,0,,,.F.,,.T.,,.F.,,.F.,.F.,,.F.,.F.,,'cDescTran',,,,.T.,.F.,,'Nome Transp.',1 )
			oDescTran:bWhen := {|| .F. }
			nCol += 90

		endif

	endif

	if _cPedSol == '1'	// Quando pedido de compra, exibe campo de valor de desconto negociado com fornecedor
		oDescont := TGet():New( nLin, nCol, {|u| if( PCount()==0,nDescont,nDescont:=u ) }, oDlgCar, 080, 011, PesqPict( 'SC7', 'C7_VLDESC' ),,0,,,.F.,,.T.,,.F.,,.F.,.F.,,.F.,.F.,,'nDescont',,,,.T.,.F.,,'Vlr.Desc.',1 )
		oDescont:bChange := {|| fChgCar() }
		nCol += 90
	endif

	oTotal := TGet():New( nLin, nCol, {|u| if( PCount()==0,nTotPed,nTotPed:=u ) }, oDlgCar, 080, 011, "@E 9,999,999.99",,0,,,.F.,,.T.,,.F.,,.F.,.F.,,.F.,.F.,,'nTotPed',,,,.T.,.F.,,'Total do Pedido',1 )
	oTotal:bWhen := {|| .F. }

	nCol += 90

	oTot1UN := TGet():New( nLin, nCol, {|u| if( PCount()==0,nTot1UN,nTot1UN:=u ) }, oDlgCar, 060, 011, PesqPict( 'SC7', 'C7_QUANT' ),,0,,,.F.,,.T.,,.F.,,.F.,.F.,,.F.,.F.,,'nTot1UN',,,,.T.,.F.,,'Qtd.1a UN',1 )
	oTot1UN:bWhen := {|| .F. }

	nCol += 70

	oTot2UN := TGet():New( nLin, nCol, {|u| if( PCount()==0,nTot2UN,nTot2UN:=u ) }, oDlgCar, 060, 011, PesqPict( 'SC7', 'C7_QTSEGUM' ),,0,,,.F.,,.T.,,.F.,,.F.,.F.,,.F.,.F.,,'nTot2UN',,,,.T.,.F.,,'Qtd.2a UN',1 )
	oTot2UN:bWhen := {|| .F. }
                                                                                                    
	oDlgCar:Activate(,,,.T., bValid,,bInit)
	
	SetKey( K_CTRL_R, {|| Nil } )
	SetKey( VK_F5, {|| Processa( {|lEnd| fLoadInf(,,@lEnd) }, 'Aguarde!','Analisando dados do MRP...', .T. ) } )
	SetKey( VK_F12, {|| fManPar() } )
	SetKey( VK_F7, {|| rotProd() } )
	
Return ( Nil )

/*/{Protheus.doc} putObs
Adiciona observação ao vetor por filial para evitar a perda dos dados quando é alternado o pedido no carrinho de compra
@type function
@version 12.1.2410
@author Jean Carlos Pandolfo Saggin
@since 12/09/2025
@param oBrw, object, objeto do browse
@param cFil, character, filial selecionada no combobox
@param cObs, character, observação informada pelo usuário
/*/
static function putObs( oBrw, cFil, cObs )
	aCarFil[aScan(aCarFil,{|x| x[len(x)] == cFil .and. x[carPos('C7_PRODUTO')] == oBrw:aCols[oBrw:nAt][carPos('C7_PRODUTO')] })][carPos('C7OBSM')] := cObs
	oBrw:aCols[oBrw:nAt][carPos('C7OBSM')] := iif( Empty( cObs ), LG_NO_OBS, LG_OBS )
return 

/*/{Protheus.doc} delItCar
Remove o item posicionado no carrinho de compras (oBrwCar) para a filial selecionada no combo
(cCbo) - unico caminho valido de remocao, ja que a exclusao nativa do MsNewGetDados (GD_DELETE)
foi desativada por nao atualizar aCarFil/aCarCom nem a grid principal (a linha só sumia
visualmente, mas reaparecia ao trocar de filial ou reabrir o carrinho). Verifica se o produto
ainda consta no carrinho para outra filial e, caso nao conste, desmarca-o na grid principal
(aColPro/aFullPro), remove de aCarCom e atualiza a quantidade de itens do fornecedor na grid
de carrinho por fornecedor (checkForn/oBrwFor), removendo-o do grid quando nao sobrar item
algum. Ao final, recarrega a grid do carrinho a partir de aCarFil e reprocessa totais/rateios
(fChgCar).
@type function
@version 23.0011
@author Jean Carlos Pandolfo Saggin
@since 25/08/2026
@param oBrw, object, browse do carrinho (oBrwCar)
@param cCbo, character, filial selecionada no combo do carrinho
@param cGetFor, character, fornecedor do carrinho corrente
@param cGetLoj, character, loja do fornecedor do carrinho corrente
@return nil
/*/
static function delItCar( oBrw, cCbo, cGetFor, cGetLoj )

	local cProduto := "" as character
	local nPos     := 0 as numeric
	local lOutFil  := .F. as logical

	if oBrw == Nil .or. oBrw:nAt == 0 .or. Len( oBrw:aCols ) == 0
		return Nil
	endif

	cProduto := oBrw:aCols[oBrw:nAt][carPos('C7_PRODUTO')]

	if ! MsgYesNo( 'Confirma a remoção do produto '+ AllTrim( oBrw:aCols[oBrw:nAt][carPos('C7_DESCRI')] ) +' do carrinho para esta filial?', 'Remover Item' )
		return Nil
	endif

	// Remove a linha de aCarFil (produto+fornecedor+loja+filial do combo)
	nPos := aScan( aCarFil, {|x| x[carPos('C7_PRODUTO')] == cProduto .and. x[carPos('C7_FORNECE')] == cGetFor .and.;
								  x[carPos('C7_LOJA')] == cGetLoj .and. x[len(x)] == cCbo } )
	if nPos > 0
		aDel( aCarFil, nPos )
		aSize( aCarFil, len( aCarFil )-1 )
	endif

	// Se o produto nao constar mais no carrinho (deste fornecedor/loja) para nenhuma outra filial,
	// remove de aCarCom (consolidado) e desmarca o produto na grid principal
	lOutFil := aScan( aCarFil, {|x| x[carPos('C7_PRODUTO')] == cProduto .and. x[carPos('C7_FORNECE')] == cGetFor .and. x[carPos('C7_LOJA')] == cGetLoj } ) > 0
	if ! lOutFil

		nPos := aScan( aCarCom, {|x| x[carPos('C7_PRODUTO')] == cProduto } )
		if nPos > 0
			aDel( aCarCom, nPos )
			aSize( aCarCom, len( aCarCom )-1 )
		endif

		// Atualiza a quantidade de itens do fornecedor na grid de carrinho por fornecedor (oBrwFor) -
		// checkForn recalcula a contagem a partir de aCarCom e remove o fornecedor do grid quando
		// nao sobrar nenhum item
		checkForn( cGetFor, cGetLoj )

		nPos := aScan( aColPro, {|x| x[nPosPrd] == cProduto } )
		if nPos > 0
			aColPro[nPos][nPosChk] := .F.
		endif
		nPos := aScan( aFullPro, {|x| x[nPosPrd] == cProduto } )
		if nPos > 0
			aFullPro[nPos][nPosChk] := .F.
		endif
		if oBrwPro != Nil
			oBrwPro:UpdateBrowse()
		endif

	endif

	// Recarrega a grid do carrinho a partir de aCarFil e reprocessa totais/rateios
	alterFil( oBrw, cCbo, cGetFor, cGetLoj )
	fChgCar()

return Nil

/*/{Protheus.doc} fChgObjFr
Função para alterar configurações do objeto relacionado ao tipo de frete do pedido de compra
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 5/12/2025
@param oTrans, object, Objeto onde é informada a transportadora
@param oLoja, object, Loja da transportadora (quando utilizado fornecedor)
@param cCbo, character, Combo do tipo de frete
/*/
static function fChgObjFr( oTrans, cCbo, cDescTran, oDescTran )
	
	if cCbo == 'C'		// Cif
		cTransp := CriaVar( 'C7_X_TRANS' )
		cTransLj := Nil
		oTrans:bChange := {|| cDescTran := RetField( 'SA4', 1, FWxFilial( 'SA4' ) + cTransp, 'A4_NREDUZ' ) }
		oTrans:cF3 := "SA4"
		cDescTran  := Space( TAMSX3('A4_NREDUZ')[1] )
	else
		cTransp := CriaVar( 'C7_TRANSP' )
		oTrans:bChange := {|| cDescTran := RetField( 'SA2', 1, FWxFilial( 'SA2' ) + cTransp + AllTrim(cTransLj), 'A2_NREDUZ' ) }
		oTrans:cF3 := "SA2"
		cTransLj := CriaVar( 'C7_TRANSLJ' )
		cDescTran := Space( TAMSX3('A2_NREDUZ')[1] )
	endif
	nGetFre := 0
	nPerFre := 0	
	
	oTrans:CtrlRefresh()
	oDescTran:CtrlRefresh()

return Nil

/*/{Protheus.doc} fReplica
Função de replicação de dados do carrinho para facilitar processo de preenchimento dos dados
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 3/20/2025
/*/
Static Function fReplica( aCbo, cCbo )
	
	local nX     := 0 as numeric
	local cField := "" as character
	local xInfo  := Nil
	local nLin   := 0 as numeric
	local nLinPro := 0 as numeric
	local nProFil := 0 as numeric
	local lCentral := entCent() as logical	// Compra multi-filial com entrega centralizada na filial corrente (MV_X_PNC23)
	local nQtdUM1  := 0 as numeric
	local nCbo    := aScan( aCbo, {|x| SubStr(x,1,len(cFilAnt)) == cCbo } )
	
	if oBrwCar != Nil .and. Len( oBrwCar:aCols ) > 0
		
		if aScan( aAltCar, {|x| AllTrim( x ) == AllTrim( oBrwCar:aHeader[oBrwCar:oBrowse:ColPos()][02] ) } ) > 0
			if MsgYesNo( 'Tem certeza que deseja resplicar o conteúdo do campo <b>'+ oBrwCar:aHeader[oBrwCar:oBrowse:ColPos()][01] +'</b>','Está certo disso?' )
				xInfo := oBrwCar:aCols[ oBrwCar:nAt ][ oBrwCar:oBrowse:ColPos() ]
				cField := AllTrim( oBrwCar:aHeader[ oBrwCar:oBrowse:ColPos() ][02] )
				for nX := 1 to len( oBrwCar:aCols )
					
					oBrwCar:aCols[nX][oBrwCar:oBrowse:ColPos() ] := xInfo
					nLin := aScan(aCarFil,{|x| x[carPos('C7_PRODUTO')] == oBrwCar:aCols[nX][carPos('C7_PRODUTO')] .and.;
												x[carPos('C7_FORNECE')] == oBrwCar:aCols[nX][carPos('C7_FORNECE')] .and.;
												x[carPos('C7_LOJA')] == oBrwCar:aCols[nX][carPos('C7_LOJA')] .and.;
												x[len(x)] == SubStr(aCbo[nCbo],1,len(cFilAnt)) })
					
					nLinPro := aScan(aColPro,{|x| x[nPosPrd] == oBrwCar:aCols[nX][carPos('C7_PRODUTO')] .and.;
												x[nPosFor] == oBrwCar:aCols[nX][carPos('C7_FORNECE')] .and.;
												x[nPosLoj] == oBrwCar:aCols[nX][carPos('C7_LOJA')] })
					
					nProFil := aScan( _aProdFil, {|x| x[nPosPrd] == oBrwCar:aCols[nX][carPos('C7_PRODUTO')] .and.;
													  x[len(x)] == SubStr(aCbo[nCbo],1,len(cFilAnt)) } )

					if cField == "QUANT"
						
						oBrwCar:aCols[nX][ carPos( 'TOTAL' ) ] := xInfo * oBrwCar:aCols[nX][ carPos( 'PRECO' ) ]
						oBrwCar:aCols[nX][ carPos( 'QTSEGUM' ) ] := ConvUM( oBrwCar:aCols[nX][carPos('C7_PRODUTO')], xInfo, 0, 2 )
						aCarFil[nLin][ carPos( 'QUANT' ) ] := xInfo
						aCarFil[nLin][ carPos( 'TOTAL' ) ] := oBrwCar:aCols[nX][ carPos( 'TOTAL' ) ]
						repQtd( oBrwCar:aCols[nX][carPos('C7_PRODUTO')], xInfo, nProFil, nLinPro, lCentral )

					elseif cField == 'PRECO'
						
						oBrwCar:aCols[nX][ carPos( 'TOTAL' ) ] := xInfo * oBrwCar:aCols[nX][ carPos( 'QUANT' ) ]
						oBrwCar:aCols[nX][ carPos( 'VALSEGUM' ) ] := iif( oBrwCar:aCols[nX][ carPos( 'QTSEGUM' ) ] > 0, oBrwCar:aCols[nX][ carPos( 'TOTAL' ) ] / oBrwCar:aCols[nX][ carPos( 'QTSEGUM' ) ], 0 )
						aCarFil[nLin][ carPos( 'PRECO' ) ] := xInfo
						aCarFil[nLin][ carPos( 'TOTAL' ) ] := oBrwCar:aCols[nX][ carPos( 'TOTAL' ) ]
						repPrc( nProFil, nLinPro, xInfo )

					elseif cField == 'TOTAL'
						oBrwCar:aCols[nX][ carPos( 'PRECO' ) ] := xInfo / oBrwCar:aCols[nX][ carPos( 'QUANT' ) ]
						oBrwCar:aCols[nX][ carPos( 'VALSEGUM' ) ] := iif( oBrwCar:aCols[nX][ carPos( 'QTSEGUM' ) ] > 0, xInfo / oBrwCar:aCols[nX][ carPos( 'QTSEGUM' ) ], 0 )
						aCarFil[nLin][ carPos( 'TOTAL' ) ] := xInfo
						aCarFil[nLin][ carPos( 'PRECO' ) ] := oBrwCar:aCols[nX][ carPos( 'PRECO' ) ]
						repPrc( nProFil, nLinPro, oBrwCar:aCols[nX][ carPos( 'PRECO' ) ] )

					elseif cField == 'VALSEGUM'
						// Mesmos cálculos da edição da célula (U_FMANCAR)
						oBrwCar:aCols[nX][ carPos( 'TOTAL' ) ] := xInfo * oBrwCar:aCols[nX][ carPos( 'QTSEGUM' ) ]
						if oBrwCar:aCols[nX][ carPos( 'QUANT' ) ] > 0
							oBrwCar:aCols[nX][ carPos( 'PRECO' ) ] := oBrwCar:aCols[nX][ carPos( 'TOTAL' ) ] / oBrwCar:aCols[nX][ carPos( 'QUANT' ) ]
						endif
						aCarFil[nLin][ carPos( 'VALSEGUM' ) ] := xInfo
						aCarFil[nLin][ carPos( 'TOTAL' ) ] := oBrwCar:aCols[nX][ carPos( 'TOTAL' ) ]
						aCarFil[nLin][ carPos( 'PRECO' ) ] := oBrwCar:aCols[nX][ carPos( 'PRECO' ) ]
						repPrc( nProFil, nLinPro, oBrwCar:aCols[nX][ carPos( 'PRECO' ) ] )

					elseif cField == 'QTSEGUM'
						// Mesma conversão da edição da célula (U_FMANCAR): quantidade na 1a unidade pelo fator de conversão do produto
						nQtdUM1 := ConvUM( oBrwCar:aCols[nX][carPos('C7_PRODUTO')], xInfo, xInfo, 1 )
						oBrwCar:aCols[nX][ carPos( 'QUANT' ) ] := nQtdUM1
						oBrwCar:aCols[nX][ carPos( 'TOTAL' ) ] := nQtdUM1 * oBrwCar:aCols[nX][ carPos( 'PRECO' ) ]
						if xInfo > 0
							oBrwCar:aCols[nX][ carPos( 'VALSEGUM' ) ] := oBrwCar:aCols[nX][ carPos( 'TOTAL' ) ] / xInfo
						endif
						aCarFil[nLin][ carPos( 'QTSEGUM' ) ] := xInfo
						aCarFil[nLin][ carPos( 'QUANT' ) ] := nQtdUM1
						aCarFil[nLin][ carPos( 'TOTAL' ) ] := oBrwCar:aCols[nX][ carPos( 'TOTAL' ) ]
						aCarFil[nLin][ carPos( 'VALSEGUM' ) ] := oBrwCar:aCols[nX][ carPos( 'VALSEGUM' ) ]
						repQtd( oBrwCar:aCols[nX][carPos('C7_PRODUTO')], nQtdUM1, nProFil, nLinPro, lCentral )

					endif

				next nX
				oBrwCar:ForceRefresh()
			EndIf
		Else
			MsgStop( 'Você está tentando replicar o conteúdo do campo <b>'+ oBrwCar:aHeader[oBrwCar:oBrowse:ColPos()][01] +'</b> e ele não permite receber alterações!','Operação não permitida!' )
		EndIf
	EndIf
	
Return ( Nil )

/*/{Protheus.doc} fGrvPed
Função para gravação dos dados do pedido de compras de acordo com os dados do grid
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 7/31/2019
@param oCbo, object, objeto do combo
@param aCbo, array, array do combo
@param cCbo, character, conteúdo do combo
@param cFornece, character, fornecedor
@param cLoja, character, loja
@return logical, lAllOk - indica se conseguiu realizar a inclusão do pedido de compra
/*/
Static Function fGrvPed( oCbo, aCbo, cCbo, cFornece, cLoja )
	
	Local aCol := {} as array
	Local aHea := oBrwCar:aHeader
	Local aCab := {}
	Local aIte := {}
	Local aLin := {}
	Local nX   := 0
	Local nPrd := aScan( aHea, {|x| AllTrim( x[02] ) == 'C7_PRODUTO' } )
	Local nQtd := aScan( aHea, {|x| AllTrim( x[02] ) == 'QUANT'      } )
	Local nPrc := aScan( aHea, {|x| AllTrim( x[02] ) == 'PRECO'      } )
	Local nTot := aScan( aHea, {|x| AllTrim( x[02] ) == 'TOTAL'      } )
	// Local nDes := aScan( aHea, {|x| AllTrim( x[02] ) == 'C7_DESCRI'  } )
	Local nUnM := aScan( aHea, {|x| AllTrim( x[02] ) == 'C7_UM'      } )
	Local nIni := aScan( aHea, {|x| AllTrim( x[02] ) == 'DINICOM'    } )
	Local nEnt := aScan( aHea, {|x| AllTrim( x[02] ) == 'DATPRF'     } )
	Local nLoc := aScan( aHea, {|x| AllTrim( x[02] ) == 'C7_LOCAL'   } )
	Local nObs := aScan( aHea, {|x| AllTrim( x[02] ) == 'C7OBSM'     } )
	local nVFr := aScan( aHea, {|x| AllTrim( x[02] ) == 'C7_VALFRE'  } )
	local nDesc := aScan( aHea, {|x| AllTrim( x[02] ) == 'C7_VLDESC' } )
	local nCbo := 0 as numeric
	local lSuccess := .T. as logical
	local nField   := 0 as numeric
	local lPEPNC03 := ExistBlock( "PEPNC03" )
	local aRetPE   := Nil
	local nValFrt  := 0 as numeric
	local cItem    := StrZero( 0, TAMSX3('C7_ITEM')[1] )
	local aAuxWF   := {} as array
	local oProcess as object
	local oHTML    as object
	local cMailCom := "" as character
	local nLin     := 0 as numeric
	local cColor   := "" as character
	local cFilHist := cFilAnt
	local cObs     := "" as character
	local aProdOk  := {} as array
	local cProdOk  := "" as character
	local nQtdOk   := 0  as numeric
	local lCentral := entCent() as logical		// Compra multi-filial com entrega centralizada na filial corrente (MV_X_PNC23)
	local cFilOk   := "" as character
	local lEnvWf   := .F. as logical		// Envio do workflow da solicitação ao comprador
	
	Private lMsErroAuto := .F.
	
	// Valida preenchimento dos dados do carrinho antes de prosseguir
	if ! fValPed()
		hlp( 'A T E N Ç Ã O ',;
			'Existem informações inconsistentes e/ou que não foram preenchidas corretamente.',;
			'Revise os dados do carrinho de compras e tente novamente.' )
		Return .F.
	endif
	// Entrega centralizada (MV_X_PNC23) com o cálculo individual por filial: o usuário confirma, ciente do risco de
	// compra em dobro, antes de gerar o pedido/solicitação
	if ! avEntCen( .T. )
		Return .F.
	endif

	ProcRegua( len( aCbo ) )

	if len( aCbo ) > 0
		for nCbo := 1 to len( aCbo )
			
			oCbo:Select( nCbo )
			if ssWebOn()
				// Nova interface: carrinho da filial carregado e totais recalculados pelo combo oculto
				ssCarSel( SubStr( aCbo[nCbo], 1, len( cFilAnt ) ) )
			endif
			aCol := oBrwCar:aCols

			cFilAnt := SubStr(aCbo[nCbo],1,len(cFilAnt))
			FWSM0Util():setSM0PositionBycFilAnt()
			
			nValFrt := 0
			aEval( aCol, {|x| nValFrt += iif( nVFr > 0, x[nVFr], 0 ) } )
			
			IncProc( 'Gerando '+ iif( _cPedSol == '1', 'pedido', 'solicitação' ) +' para a filial '+ cFilAnt +'...' )

			aCab := {}
			if _cPedSol == '1' // Pedido
			
				cDoc := GetSXENum("SC7","C7_NUM")
				SC7->(dbSetOrder(1))
				While SC7->(dbSeek(xFilial("SC7")+cDoc))
					ConfirmSX8()
					cDoc := GetSXENum("SC7","C7_NUM")
				EndDo
				ConfirmSX8()
				aAdd( aCab, { "C7_FILIAL"  , SubStr(aCbo[nCbo],1,len(cFilAnt)), Nil } )
				aAdd( aCab, { "C7_NUM"     , cDoc   , Nil } )
				aAdd( aCab, { "C7_EMISSAO" , dGetEmi, Nil } )
				aAdd( aCab, { "C7_FORNECE" , cGetFor, Nil } )
				aAdd( aCab, { "C7_LOJA"    , cGetLoj, Nil } )
				aAdd( aCab, { "C7_COND"    , cGetCon, Nil } )
				aAdd( aCab, { "C7_CONTATO" , cContat, Nil } )
				aAdd( aCab, { "C7_TPFRETE" , cCboFrt, Nil } )
				if cCboFrt == 'C'		// CIF
					aAdd( aCab, { "C7_FRETE"  , nValFrt, Nil } )
				elseif cCboFrt == 'F'
					aAdd( aCab, { 'C7_FRETCON', nValFrt, Nil } )
					if ! Empty( cTransp )
						aAdd( aCab, { "C7_TRANSP", cTransp, Nil } )
						aAdd( aCab, { "C7_TRANSLJ", cTransLj, Nil } )
					endif
				endif
				
				aIte  := {}
				cItem := StrZero( 0, TAMSX3('C7_ITEM')[1] )
				For nX := 1 to Len( aCol )
					
					if !aCol[nX][Len(aHea)+1]
						
						cItem := Soma1(cItem)
						aAdd( aLin, { "C7_ITEM", cItem, Nil } )
						if nPrd > 0
							aAdd( aLin, { "C7_PRODUTO", aCol[nX][nPrd], Nil } )
						endif
						// if nDes > 0
						// 	aAdd( aLin, { "C7_DESCRI" , aCol[nX][nDes], Nil } )
						// endif
						if nUnM > 0
							aAdd( aLin, { "C7_UM"     , aCol[nX][nUnM], Nil } )
						endif
						if nQtd > 0
							aAdd( aLin, { "C7_QUANT"  , aCol[nX][nQtd], Nil } )
						endif
						if nPrc > 0
							aAdd( aLin, { "C7_PRECO"  , aCol[nX][nPrc], Nil } )
						endif
						if nTot > 0
							aAdd( aLin, { "C7_TOTAL"  , aCol[nX][nTot], Nil } )
						endif
						if nIni > 0
							aAdd( aLin, { "C7_DINICOM", aCol[nX][nIni], Nil } )
						endif
						if nEnt > 0
							aAdd( aLin, { "C7_DATPRF" , aCol[nX][nEnt], Nil } )
						endif
						if nLoc > 0
							aAdd( aLin, { "C7_LOCAL"  , aCol[nX][nLoc], Nil } )
						endif
						if nObs > 0 
							// Obtém dados de observações cadastrados por filial
							cObs := aCarFil[aScan(aCarFil,{|x| x[len(x)] == cFilAnt .and. x[carPos('C7_PRODUTO')] == aCol[nX][carPos('C7_PRODUTO')] })][nObs]
							aAdd( aLin, { "C7_OBSM"   , cObs, Nil } )
						endif

						if cCboFrt == 'C'		// Cif
							if SC7->( FieldPos( 'C7_X_TRANS' ) ) > 0 .and. X3Uso( GetSX3Cache( 'C7_X_TRANS', 'X3_USADO' ) ) .and. ! Empty( cTransp )
								aAdd( aLin, { "C7_X_TRANS", cTransp, Nil } )
							endif
							if nVFr > 0	.and. aCol[nX][nVFr] > 0
								aAdd( aLin, { "C7_VALFRE", aCol[nX][nVFr], Nil } )
							endif
						endif

						if carPos( 'QTSEGUM' ) > 0 .and. aCol[nX][carPos('QTSEGUM')] > 0
							aAdd( aLin, { "C7_QTSEGUM", aCol[nX][carPos('QTSEGUM')], Nil } )
						endif

						if nDesc > 0 .and. aCol[nX][nDesc] > 0
							aAdd( aLin, { "C7_VLDESC", aCol[nX][nDesc], Nil } )
						endif

						// Tratamento para adicionar gravação de campos que possam ter sido incluídos no header e no aCols através de pontos de entrada.
						for nField := 1 to len( aHea )
							if aScan( aLin, {|x| AllTrim(x[1]) == AllTrim(aHea[nField][2]) } ) == 0 .and.;
							aScan( aCab, {|x| AllTrim(x[1]) == AllTrim(aHea[nField][2]) } ) == 0 .and.; 
							SC7->( FieldPos( aHea[nField][2] ) ) > 0 .and. ! AllTrim(aHea[nField][2]) $ "C7_VALFRE|C7_DESCRI"

								if ! ( GetSX3Cache( aHea[nField][2], 'X3_TIPO' ) $ "C|M" .and. Empty( aCol[nX][nField] ) )
									aAdd( aLin, { aHea[nField][2], aCol[nX][nField], Nil  } )
								endif
							endif
						next nField
						
						aAdd( aIte, aClone( aLin ) )
						aLin := {}
						
					EndIf
					
				Next nX
				
				if lPEPNC03
					// PE para gravação de dados complementares no pedido de compra
					aRetPE := ExecBlock( "PEPNC03",.F., .F., { aHea, aCol, aCab, aIte } )
					if ValType( aRetPE ) == 'A' .and. len( aRetPE ) == 2
						aCab := aClone( aRetPE[1] )
						aIte := aCLone( aRetPE[2] )
					endif
				endif

				lMsErroAuto := .F.
				MSExecAuto({|a,b,c,d| MATA120(a,b,c,d)}, 1, aCab, aIte, 3 )

				// Dupla checagem: a rotina padrão pode indicar falha mesmo com o pedido gravado (ex.: mensagem de interpretação
				// de fórmula emitida depois da gravação). Se o pedido está no Protheus igual ao carrinho, a inclusão é válida
				if lMsErroAuto .and. pedGrav( aCab, aIte )
					lMsErroAuto := .F.
				endif
				
				if lMsErroAuto
					lSuccess := .F.
					MostraErro()
				Else 
					
					// Remove os registros por filial
					for nX := 1 to len( aCol )
						aDel( aCarFil, aScan( aCarFil, {|x| x[carPos('C7_PRODUTO')] == aCol[nX][carPos('C7_PRODUTO')] .and.;
															x[carPos('C7_FORNECE')] == aCol[nX][carPos('C7_FORNECE')] .and.;
															x[carPos('C7_LOJA')]    == aCol[nX][carPos('C7_LOJA')] .and.;
															x[len(x)] == SubStr(aCbo[nCbo],1,len(cFilAnt)) } ) )		
						aSize( aCarFil, len( aCarFil )-1 )		
					next nX
					saveData( 'carrinho_filial', aCarFil, aHeaCar )

					// Acumula produto/quantidade incluidos com sucesso, para atualizar a grid principal sem recalcular tudo
					cFilOk := SubStr( aCbo[nCbo], 1, len( cFilAnt ) )
					for nX := 1 to len( aIte )
						cProdOk := aIte[nX][ aScan( aIte[nX], {|y| AllTrim(y[1]) == "C7_PRODUTO" } ) ][2]
						nQtdOk  := aIte[nX][ aScan( aIte[nX], {|y| AllTrim(y[1]) == "C7_QUANT"   } ) ][2]
						// Na entrega centralizada (MV_X_PNC23) a quantidade é separada entre as filiais analisadas, na proporção da demanda
						addPrdOk( aProdOk, cProdOk, nQtdOk, cFilOk, lCentral )
					next nX

					if ssWebOn()
						// Nova interface: impressão e e-mail do pedido ficam disponíveis na página, depois da geração
						aAdd( aSSDocs, { 'PC', SC7->C7_FILIAL, SC7->C7_NUM, nTotPed, len( aIte ) } )
					else
						if MsgYesNo( 'Pedido de compra número <b>'+ SC7->C7_NUM +'</b> gerado com SUCESSO!'+;
									 iif( ! SubStr(aCbo[nCbo],1,len(cFilAnt)) == cFilAnt, ' Entrega na filial: '+ SubStr(aCbo[nCbo],1,len(cFilAnt)), '' )  +'. Deseja realizar a impressão do pedido?','S U C E S S O ! Pedido Nro. '+ SC7->C7_NUM +'' )
							GMPCPrint( SC7->C7_FILIAL, SC7->C7_NUM )
						endif

						if AllTrim(SuperGetMv( "MV_ENVPED",, '0')) $ '1|2' .and.; 
						MsgYesNo( 'Gostaria de realizar o envio do pedido de compra diretamente para o e-mail do fornecedor?', 'Enviar Pedido por e-Mail?' )
							Processa({|| sndMail( SC7->C7_NUM ), 'Preparando envio de e-mail para o fornecedor...', 'Aguarde' }) 
						endif
					endif
				EndIf
			else
				DBSelectArea( 'SC1' )
				SC1->( DBSetOrder( 1 ) )

				aAdd( aCab, { "C1_FILIAL"  , SubStr(aCbo[nCbo],1,len(cFilAnt)), Nil } )
				cDoc := GetSXENum("SC1","C1_NUM")
				SC1->(dbSetOrder(1))
				While SC1->(dbSeek(xFilial("SC1")+cDoc))
					ConfirmSX8()
					cDoc := GetSXENum("SC1","C1_NUM")
				EndDo
				ConfirmSX8()
				aAdd( aCab, { "C1_NUM"     , cDoc   , Nil } )
				aAdd( aCab, { "C1_EMISSAO" , dGetEmi, Nil } )
				aAdd( aCab, { "C1_SOLICIT" , cUserName, Nil } )
				if ! Empty( cGetCom ) 	// Verifica se o código do comprador está preenchido para enviar na execauto
					aAdd( aCab, { "C1_CODCOMP" , cGetCom, Nil } )
				endif
				aAdd( aCab, { "C1_FILENT"  , SubStr(aCbo[nCbo],1,len(cFilAnt)), Nil } )
				
				aIte := {}
				cItem := StrZero( 0, TAMSX3('C1_ITEM')[1] )
				For nX := 1 to Len( aCol )
					
					if !aCol[nX][Len(aHea)+1]
						
						cItem := Soma1(cItem)
						aAdd( aLin, { "C1_ITEM", cItem, Nil } )
						if nPrd > 0
							aAdd( aLin, { "C1_PRODUTO", aCol[nX][nPrd], Nil } )
						endif
						if nUnM > 0
							aAdd( aLin, { "C1_UM"     , aCol[nX][nUnM], Nil } )
						endif
						
						if nPrc > 0
							aAdd( aLin, { "C1_OBS"  , aCol[nX][nObs], Nil } )
						endif
						if nIni > 0
							aAdd( aLin, { "C1_EMISSAO", aCol[nX][nIni], Nil } )
						endif
						if nEnt > 0
							aAdd( aLin, { "C1_DATPRF" , aCol[nX][nEnt], Nil } )
						endif
						if nLoc > 0
							aAdd( aLin, { "C1_LOCAL"  , aCol[nX][nLoc], Nil } )
						endif

						if nQtd > 0
							aAdd( aLin, { "C1_QUANT"  , aCol[nX][nQtd], Nil } )
						endif

						if nPrc > 0 .and. aCol[nX][nPrc] > 0
							aAdd( aLin, { "C1_VUNIT", aCol[nX][nPrc], Nil } )
						endif
						
						aAdd( aIte, aClone( aLin ) )
						aLin := {}
						
					EndIf
					
				Next nX

				lMsErroAuto := .F.
				MSExecAuto({|a,b,c| MATA110(a,b,c)}, aCab, aIte, 3 )
				
				if lMsErroAuto
					lSuccess := .F.
					MostraErro()
				Else 
					
					// Remove os registros por filial
					for nX := 1 to len( aCol )
						aDel( aCarFil, aScan( aCarFil, {|x| x[carPos('C7_PRODUTO')] == aCol[nX][carPos('C7_PRODUTO')] .and.;
															x[carPos('C7_FORNECE')] == aCol[nX][carPos('C7_FORNECE')] .and.;
															x[carPos('C7_LOJA')]    == aCol[nX][carPos('C7_LOJA')] .and.;
															x[len(x)] == SubStr(aCbo[nCbo],1,len(cFilAnt)) } ) )		
						aSize( aCarFil, len( aCarFil )-1 )		
					next nX
					saveData( 'carrinho_filial', aCarFil, aHeaCar )

					// Acumula produto/quantidade incluidos com sucesso, para atualizar a grid principal sem recalcular tudo
					cFilOk := SubStr( aCbo[nCbo], 1, len( cFilAnt ) )
					for nX := 1 to len( aIte )
						cProdOk := aIte[nX][ aScan( aIte[nX], {|y| AllTrim(y[1]) == "C1_PRODUTO" } ) ][2]
						nQtdOk  := aIte[nX][ aScan( aIte[nX], {|y| AllTrim(y[1]) == "C1_QUANT"   } ) ][2]
						// Na entrega centralizada (MV_X_PNC23) a quantidade é separada entre as filiais analisadas, na proporção da demanda
						addPrdOk( aProdOk, cProdOk, nQtdOk, cFilOk, lCentral )
					next nX

					if ssWebOn()
						aAdd( aSSDocs, { 'SC', SubStr( aCbo[nCbo], 1, len( cFilAnt ) ), SC1->C1_NUM, nTotPed, len( aIte ) } )
					endif
					aAuxWF   := U_JSWFSOL()
					cMailCom := getMailCom( cGetCom )
					// Valida estrutura e tambem existência de comprador ligado à solicitação
					if len( aAuxWF ) == 2 .and. aAuxWF[1] .and. ! Empty( cMailCom )
						if ssWebOn()
							lEnvWf := _lWebWf		// Nova interface: resposta dada na página antes da geração
						else
							lEnvWf := MsgYesNo('Solicitação de compra número <b>'+ SC1->C1_NUM +'</b> gerada com SUCESSO para a filial '+ SubStr(aCbo[nCbo],1,len(cFilAnt)) +', gostaria de enviar notificação (workflow) ao comprador?', 'S U C E S S O ! Solicitação '+ SC1->C1_NUM )
						endif
						If lEnvWf
							
							oProcess := TWFProcess():new( "JSPAICOM", OemToAnsi( 'Solicitação de Compra' ) )
							oProcess:NewTask( "SOLICITA", aAuxWF[2] )
							oProcess:cSubject := "[PAINEL DE COMPRAS] Nova Solicitação número "+ SC1->C1_NUM
							oProcess:cTo      := cMailCom				

							oHTML := oProcess:oHTML
							oHTML:ValByName("EMPRESA", OemToAnsi( SM0->M0_FILIAL ) )
							oHTML:ValByName("TITULOMSG", OemToAnsi( "Nova Solicitação incluída com número "+ SC1->C1_NUM ) )
							oHTML:ValByName("SOLICITACAO", OemToAnsi( SC1->C1_NUM ) )
							oHTML:ValByName("USUARIO", OemToAnsi( Capital( AllTrim( UsrFullName( __cUserID ) ) ) ) )
							oHTML:ValByName("DATAHORA", OemToAnsi( FWTimeStamp(2) ) )
							
							for nX := 1 to len( aCol )
								nLin++	

								if nLin % 2 != 0
									cColor := "#dcdcdc"
								Else
									cColor := "#fff"
								EndIf
								
								aAdd((oHTML:ValByName("IT.CLPRODUTO"     )), cColor  )
								aAdd((oHTML:ValByName("IT.PRODUTO"       )), AllTrim( aCol[nX][nPrd] ) )
								aAdd((oHTML:ValByName("IT.CLDESCRICAO"   )), cColor  )
								aAdd((oHTML:ValByName("IT.DESCRICAO"     )), AllTrim( RetField( 'SB1', 1, FWxFilial( 'SB1' ) + aCol[nX][nPrd], 'B1_DESC' ) ) )
								aAdd((oHTML:ValByName("IT.CLUNIMED"      )), cColor  )
								aAdd((oHTML:ValByName("IT.UNIMED"        )), AllTrim( aCol[nX][nUnM] ) )
								aAdd((oHTML:ValByName("IT.CLNECESSIDADE" )), cColor  )
								aAdd((oHTML:ValByName("IT.NECESSIDADE"   )), AllTrim( Transform( aCol[nX][nQtd], GetSX3Cache( 'C1_QUANT', 'X3_PICTURE' ) ) ) )

							next nX

							oProcess:Start()
							oProcess:Finish()
							WFSENDMAIL()

						endif
					elseif ! ssWebOn()
						MsgInfo( 'Solicitação de compra número <b>'+ SC1->C1_NUM +'</b> gerada com SUCESSO para a filial '+ SubStr(aCbo[nCbo],1,len(cFilAnt)) +'!','S U C E S S O ! Solicitação '+ SC1->C1_NUM )
					endif

				EndIf
			endif

		next nCbo
		cFilAnt := cFilHist
		FWSM0Util():setSM0PositionBycFilAnt()

	endif

	if lSuccess
		
		// Se realizou inclusão do pedido de compra, elimina o carrinho de compra do fornecedor
		RecLock( 'FORTMP', .F. )
		FORTMP->( DBDelete() )
		FORTMP->( MsUnlock() )
		oBrwFor:LineRefresh()

		// Remove todos os itens do carrinho
		while aScan( aCarCom, {|x| x[carPos('C7_FORNECE')] == cFornece .and. x[carPos('C7_LOJA')] == cLoja } ) > 0
			aDel( aCarCom, aScan( aCarCom, {|x| x[carPos('C7_FORNECE')] == cFornece .and. x[carPos('C7_LOJA')] == cLoja } ) )
			aSize( aCarCom, Len( aCarCom )-1 )
		end
		saveData('carrinho', aCarCom, aHeaCar)
		if len( aCarCom ) == 0
			// Elimina arquivo temporário do carrinho se não houverem mais registros
			fErase( U_JSPATHSV() )
		endif

		// Atualiza a grid principal sem recalcular tudo: desmarca e recalcula apenas os produtos incluidos
		fAtuPosPed( aProdOk )
	endif
	
Return ( lSuccess )

/*/{Protheus.doc} pedGrav
Dupla checagem da inclusão do pedido de compra: quando o ExecAuto da rotina padrão (MATA120) devolve erro, verifica
se o pedido foi gravado mesmo assim, exatamente igual ao carrinho. Há casos em que o pedido é gravado e uma mensagem
emitida depois da gravação (ex.: AJUDA:FORMUL, interpretação de fórmula) marca a execução como falha.
A busca é feita pelo número reservado para esta inclusão (confirmado antes do ExecAuto e inexistente até então),
conferindo fornecedor, loja e todos os itens (item, produto, quantidade e preço). Confirmada a gravação, posiciona o
SC7 no pedido (usado na mensagem de sucesso, na impressão e no envio por e-mail) e registra o ocorrido no log do servidor
@type function
@version 25.0006
@author Jean Carlos Pandolfo Saggin
@since 30/10/2026
@param aCab, array, cabeçalho enviado ao ExecAuto (C7_NUM, C7_FORNECE e C7_LOJA)
@param aIte, array, itens enviados ao ExecAuto
@return logical, lGravou - .T. quando o pedido está gravado e confere com o carrinho
/*/
Static Function pedGrav( aCab, aIte )

	Local lGravou := .F. as logical
	Local aGrav   := {} as array
	Local oExec   as object
	Local cQuery  := "" as character
	Local cAlias  := "" as character
	Local cNumPed := "" as character
	Local cForn   := "" as character
	Local cLojFor := "" as character
	Local nX      := 0 as numeric
	Local nPos    := 0 as numeric
	Local nCpo    := 0 as numeric
	Local nTolQtd := 1 / ( 10 ^ TAMSX3( 'C7_QUANT' )[2] ) as numeric
	Local nTolPrc := 1 / ( 10 ^ TAMSX3( 'C7_PRECO' )[2] ) as numeric

	nCpo := aScan( aCab, {|x| AllTrim( x[1] ) == 'C7_NUM' } )
	if nCpo > 0
		cNumPed := aCab[nCpo][2]
	endif
	nCpo := aScan( aCab, {|x| AllTrim( x[1] ) == 'C7_FORNECE' } )
	if nCpo > 0
		cForn := AllTrim( aCab[nCpo][2] )
	endif
	nCpo := aScan( aCab, {|x| AllTrim( x[1] ) == 'C7_LOJA' } )
	if nCpo > 0
		cLojFor := AllTrim( aCab[nCpo][2] )
	endif

	if ! Empty( cNumPed ) .and. Len( aIte ) > 0
		cQuery := "SELECT SC7.C7_ITEM, SC7.C7_PRODUTO, SC7.C7_QUANT, SC7.C7_PRECO, SC7.C7_FORNECE, SC7.C7_LOJA "
		cQuery += "FROM "+ RetSqlName( 'SC7' ) +" SC7 "
		cQuery += "WHERE SC7.C7_FILIAL = ? AND SC7.C7_NUM = ? AND SC7.D_E_L_E_T_ = ' ' "
		cQuery += "ORDER BY SC7.C7_ITEM "
		oExec := FwExecStatement():New( ChangeQuery( cQuery ) )
		oExec:SetString( 1, xFilial( 'SC7' ) )
		oExec:SetString( 2, cNumPed )
		cAlias := oExec:OpenAlias()
		while ! ( cAlias )->( EOF() )
			aAdd( aGrav, { ( cAlias )->C7_ITEM, AllTrim( ( cAlias )->C7_PRODUTO ), ( cAlias )->C7_QUANT, ( cAlias )->C7_PRECO,;
			               AllTrim( ( cAlias )->C7_FORNECE ), AllTrim( ( cAlias )->C7_LOJA ) } )
			( cAlias )->( DBSkip() )
		end
		( cAlias )->( DBCloseArea() )
		oExec:Destroy()

		// Mesma quantidade de itens do carrinho, e cada item enviado gravado com os mesmos dados
		lGravou := Len( aGrav ) == Len( aIte )
		for nX := 1 to Len( aIte )
			nPos := 0
			nCpo := aScan( aIte[nX], {|y| AllTrim( y[1] ) == 'C7_ITEM' } )
			if nCpo > 0
				nPos := aScan( aGrav, {|x| x[1] == aIte[nX][nCpo][2] } )
			endif
			if nPos == 0 .or. ! ( aGrav[nPos][5] == cForn ) .or. ! ( aGrav[nPos][6] == cLojFor )
				lGravou := .F.
			else
				nCpo := aScan( aIte[nX], {|y| AllTrim( y[1] ) == 'C7_PRODUTO' } )
				if nCpo > 0 .and. ! ( AllTrim( aIte[nX][nCpo][2] ) == aGrav[nPos][2] )
					lGravou := .F.
				endif
				// Quantidade e preço com tolerância de uma unidade da última casa decimal do campo (arredondamento)
				nCpo := aScan( aIte[nX], {|y| AllTrim( y[1] ) == 'C7_QUANT' } )
				if nCpo > 0 .and. Abs( aIte[nX][nCpo][2] - aGrav[nPos][3] ) >= nTolQtd
					lGravou := .F.
				endif
				nCpo := aScan( aIte[nX], {|y| AllTrim( y[1] ) == 'C7_PRECO' } )
				if nCpo > 0 .and. Abs( aIte[nX][nCpo][2] - aGrav[nPos][4] ) >= nTolPrc
					lGravou := .F.
				endif
			endif
		next nX
	endif

	if lGravou
		// Posiciona no pedido gravado: a mensagem de sucesso, a impressão e o envio por e-mail usam o SC7 posicionado
		SC7->( DBSetOrder( 1 ) )
		lGravou := SC7->( DBSeek( xFilial( 'SC7' ) + cNumPed ) )
	endif

	if lGravou
		FWLogMsg( 'WARN', /*cTransactionId*/, 'SMARTSUPPLY', 'GMPAICOM', '', '01', 'Pedido de compra '+ cNumPed +' (filial '+ cFilAnt +;
		          ', fornecedor '+ cForn +'/'+ cLojFor +'): a rotina padrão indicou erro na inclusão, mas o pedido foi gravado '+;
		          'igual ao carrinho e foi considerado incluído' )
	endif

Return lGravou

/*/{Protheus.doc} fAtuPosPed
Atualiza a grid principal de produtos apos a inclusao de pedido/solicitacao de compra,
desmarcando e recalculando em memoria apenas os produtos incluidos - sem nova consulta ao banco.
@type function
@version 12.1.2510
@author Jean Carlos Pandolfo Saggin
@since 15/07/2026
@param aProds, array, vetor { cProduto, nQtd, cFilial } com os itens incluidos com sucesso
/*/
Static Function fAtuPosPed( aProds )

	local nX    := 0 as numeric
	local nAch  := 0 as numeric
	local nAchF := 0 as numeric

	if len( aProds ) == 0
		return Nil
	endif

	for nX := 1 to len( aProds )

		nAch := aScan( aFullPro, {|x| x[nPosPrd] == aProds[nX][1] } )
		if nAch == 0
			loop
		endif

		if _cPedSol == '1'
			aFullPro[nAch][nPosQtd] += aProds[nX][2]		// Ped. Compra
		else
			aFullPro[nAch][nPosSol] += aProds[nX][2]		// Solicitado
		endif

		// Atualiza tambem a linha correspondente de _aProdFil (mesmo produto e mesma filial), para
		// que o recalculo de necessidade (fGrpCalNec, via chgFilter logo abaixo) reflita o pedido/
		// solicitacao incluido na filial correta, nao so no total consolidado
		nAchF := aScan( _aProdFil, {|x| x[nPosPrd] == aProds[nX][1] .and. x[len(x)] == aProds[nX][3] } )
		if nAchF > 0
			if _cPedSol == '1'
				_aProdFil[nAchF][nPosQtd] += aProds[nX][2]
			else
				_aProdFil[nAchF][nPosSol] += aProds[nX][2]
			endif
			// Recalcula a sugestão da filial com o pedido/solicitação incluído (no modo individual por filial, fGrpCalNec
			// soma a sugestão de cada filial, que sem o recálculo voltaria com o valor anterior à inclusão)
			recFilNec( nAchF )
		endif

		fRecalcNec( nAch )

		// Desmarca: o produto acabou de ser incluido no pedido/solicitacao
		aFullPro[nAch][nPosChk] := .F.

	next nX

	// Reprocessa a grid em tela reaproveitando os filtros ativos, sem nova consulta ao banco
	aColPro := chgFilter()
	oBrwPro:SetArray( aColPro )
	oBrwPro:UpdateBrowse()

	// Atualiza o browse de fornecedores para refletir os itens que ainda restam no carrinho
	oBrwFor:Refresh( .T. /* lGoTop */ )
	oBrwFor:UpdateBrowse()

Return Nil

/*/{Protheus.doc} fRecalcNec
Reaplica em memoria, para uma linha ja existente em aFullPro, as mesmas formulas de projecao de
duracao de estoque e de necessidade de compra do carregamento completo (fLoadInf/chgFilter),
sem nova consulta ao banco.
@type function
@version 12.1.2510
@author Jean Carlos Pandolfo Saggin
@since 15/07/2026
@param nAch, numeric, posicao do produto em aFullPro
/*/
Static Function fRecalcNec( nAch )

	local nPrjEst := 0  as numeric
	local nDurPrv := 0  as numeric
	local aInfPrd := {} as array

	nPrjEst := Round( ( aFullPro[nAch][nPosEmE] - aFullPro[nAch][nPosEMi] + aFullPro[nAch][nPosQtd] + aFullPro[nAch][nPosOrd] ) / aFullPro[nAch][nPosCon], 0 )
	if nPrjEst > 999
		nPrjEst := 999
	elseif nPrjEst < 0
		nPrjEst := 0
	endif
	aFullPro[nAch][nPosDur] := nPrjEst

	nDurPrv := Round( ( aFullPro[nAch][nPosEmE] - aFullPro[nAch][nPosEMi] + aFullPro[nAch][nPosQtd] + aFullPro[nAch][nPosBlq] + aFullPro[nAch][nPosOrd] ) / aFullPro[nAch][nPosCon], 0 ) - aFullPro[nAch][nPosLdT]
	if nDurPrv > 999
		nDurPrv := 999
	elseif nDurPrv < 0
		nDurPrv := 0
	endif
	aFullPro[nAch][nPosDuP] := nDurPrv

	aInfPrd := { nSpinBx,;
				 aFullPro[nAch][nPosLdT],;
				 aFullPro[nAch][nPosDur],;
				 aFullPro[nAch][nPosCon],;
				 aFullPro[nAch][nPosLtM],;
				 aFullPro[nAch][nPosQtE],;
				 aFullPro[nAch][nPosLtE],;
				 aFullPro[nAch][nPosEMi],;
				 aFullPro[nAch][nPosEmE],;
				 aFullPro[nAch][nPosVen],;
				 aFullPro[nAch][nPosQtd],;
				 aFullPro[nAch][nPosSol],;
				 aFullPro[nAch][nPosOrd] }
	aFullPro[nAch][nPosNec] := fCalNec( aInfPrd, cPerfil )

Return Nil

/*/{Protheus.doc} agrSaldo
Agrupa o saldo em aberto (coluna "SALDO") de uma grid (oGrid:aCols) por filial, somando as
linhas de cada filial - usado por fPedFor/fSolPend antes de chamar fAtuLinPed, para que o saldo
seja atualizado por filial em _aProdFil, nao so no total consolidado.
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 04/08/2026
@param oGrid, object, grid (MsNewGetDados) com as colunas SALDO e a coluna de filial informada
@param cCampoFil, character, nome do campo de filial na grid (C7_FILIAL ou C1_FILIAL)
@return array, aSaldoFil - vetor { {cFilial, nSaldo}, ... }
/*/
Static Function agrSaldo( oGrid, cCampoFil )

	local aSaldoFil := {} as array
	local nX        := 0  as numeric
	local nAch      := 0  as numeric
	local cFil      := "" as character
	local nPosFil   := ColPos( oGrid, cCampoFil )
	local nPosSdo   := ColPos( oGrid, 'SALDO' )

	for nX := 1 to len( oGrid:aCols )
		cFil := oGrid:aCols[nX][nPosFil]
		nAch := aScan( aSaldoFil, {|x| x[1] == cFil } )
		if nAch > 0
			aSaldoFil[nAch][2] += oGrid:aCols[nX][nPosSdo]
		else
			aAdd( aSaldoFil, { cFil, oGrid:aCols[nX][nPosSdo] } )
		endif
	next nX

Return aSaldoFil

/*/{Protheus.doc} fAtuLinPed
Atualiza em memoria a linha de um unico produto na grid principal apos a exclusao de pedido(s)/
solicitacao(es) de compra pendentes nas telas de consulta (fPedFor/fSolPend), sem nova consulta
ao banco: usa o saldo por filial ja recalculado nessas telas (agrSaldo) para atualizar tanto o
total consolidado quanto a linha de cada filial em _aProdFil, e reaplica as formulas de projecao/
necessidade de compra.
@type function
@version 12.1.2510
@author Jean Carlos Pandolfo Saggin
@since 15/07/2026
@param cProduto, character, ID do produto
@param cTipo, character, '1' = Ped. Compra (C7) ou '2' = Solicitado (C1)
@param aSaldoFil, array, vetor { {cFilial, nSaldo}, ... } com o saldo em aberto por filial (agrSaldo)
/*/
Static Function fAtuLinPed( cProduto, cTipo, aSaldoFil )

	local nAch   := aScan( aFullPro, {|x| x[nPosPrd] == cProduto } )
	local nX     := 0 as numeric
	local nAchF  := 0 as numeric
	local nValor := 0 as numeric

	if nAch == 0
		return Nil
	endif

	for nX := 1 to len( aSaldoFil )
		nValor += aSaldoFil[nX][2]
		nAchF := aScan( _aProdFil, {|x| x[nPosPrd] == cProduto .and. x[len(x)] == aSaldoFil[nX][1] } )
		if nAchF > 0
			if cTipo == '1'
				_aProdFil[nAchF][nPosQtd] := aSaldoFil[nX][2]
			else
				_aProdFil[nAchF][nPosSol] := aSaldoFil[nX][2]
			endif
			// Recalcula a sugestão da filial com o novo saldo em aberto (mesmo motivo de fAtuPosPed)
			recFilNec( nAchF )
		endif
	next nX

	if cTipo == '1'
		aFullPro[nAch][nPosQtd] := nValor
	else
		aFullPro[nAch][nPosSol] := nValor
	endif

	fRecalcNec( nAch )

	aColPro := chgFilter()
	oBrwPro:SetArray( aColPro )
	oBrwPro:UpdateBrowse()

Return Nil

/*/{Protheus.doc} getMailCom
FUnção para obter o e-mail do comprador relacionado à solicitação de compra
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 5/6/2025
@param cGetCom, character, ID do comprador
@return character, cMailCom
/*/
static function getMailCom( cGetCom )
	local cMailCom := "" as character
	local cAux     := "" as character
	default cGetCom := ""
	if ! Empty( cGetCom )
		DBSelectArea( 'SY1' )
		SY1->( DBSetOrder( 1 ) )
		if SY1->( DBSeek( FWxFilial( 'SY1' ) + cGetCom ) )
			cMailCom += AllTrim( Lower( SY1->Y1_EMAIL ) )

			if ! Empty( SY1->Y1_USER )
				// Valida se o e-mail do usuário do sistema está preenchido e se não é o mesmo e-mail cadastrado no cadastro de comprador
				cAux := AllTrim( Lower( UsrRetMail( SY1->Y1_USER ) ) )
				if ! Empty( cAux ) .and. ! cAux $ cMailCom
					cMailCom += iif( !Empty(cMailCom),';','' ) + cAux
				endif
			endif
		endif
	endif
return cMailCom

/*/{Protheus.doc} GMPCPRINT
Função para geração automática do pedido de compra diretamente pela tela do painel
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 6/6/2022
@param cPC, character, Número do pedido de compra
/*/
Static Function GMPCPRINT( cFil, cPC )
	
	local aArea    := getArea()
	local cFilHist := cFilAnt
	local lCustom  := aConfig[28] == 'C' .and. ExistBlock( 'JSRLPDCO' )		// Verifica se o modelo de relatório a ser impresso é o padrão ou o customizado
	Private lAuto  := .T.
	
	default cPC := ""

	if Empty( cPC )
		restArea( aArea )
		MsgStop( 'Número do pedido de compra <b>'+ cPC +'</b> não foi recebido corretamente na função de impressão!','F A L H A' )
		return Nil
	else
		// Tenta posicionar no pedido recebido por parâmetro na tabela SC7, se não conseguir, cai fora da função
		DBSelectArea( 'SC7' )
		SC7->( DBSetOrder( 1 ) )		// C7_FILIAL + C7_NUM + C7_ITEM
		if ! SC7->( DBSeek( cFil + cPC ) )
			restArea( aArea )
			MsgStop( 'Número do pedido de compra <b>'+ cPC +'</b> não foi recebido corretamente na função de impressão!','F A L H A' )
			return Nil
		endif
	endif

	cFilAnt := cFil
	FWSM0Util():setSM0PositionBycFilAnt()

	if lCustom
		U_JSRLPDCO( SC7->(Recno()) )
	elseif ExistBlock( 'MATR110C' )
		U_MATR110C( 'SC7', SC7->(Recno()), 1 )
	else
		MATR110( 'SC7', SC7->(Recno()), 1 )
	endif

	cFilAnt := cFilHist
	FWSM0Util():setSM0PositionBycFilAnt()

	restArea( aArea )
Return ( Nil )

/*/{Protheus.doc} fContFor
Função para redefinir contato do fornecedor com base no nome de contato informado no momento do envio do pedido
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 2/26/2025
@return logical, lValidated
/*/
Static Function fContFor()
	
	Local aArea   := GetArea()
	Local lRet    := .T.
	Local cConDef := RetField( 'SA2', 1, xFilial( 'SA2' ) + cGetFor + cGetLoj, "A2_CONTATO" )
	
	if cContat != cConDef
		DbSelectArea( 'SA2' )
		SA2->( DbSetOrder( 1 ) )
		if DbSeek( xFilial( 'SA2' ) + cGetFor + cGetLoj )
			RecLock( 'SA2', .F. )
			SA2->A2_CONTATO := cContat
			SA2->( MsUnlock() )
		EndIf
	EndIf
	
	RestArea( aArea )
Return ( lRet )


/*/{Protheus.doc} fMailFor
Função que faz a checagem e alteração do e-mail do fornecedor quando informado um e-mail diferente pelo usuário do Painel de compras
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 2/26/2025
@return logical, lValidated
/*/
Static Function fMailFor()
	
	Local aArea   := GetArea()
	Local lRet    := .T.
	Local cMaiDef := RetField( 'SA2', 1, xFilial( 'SA2' ) + cGetFor + cGetLoj, "A2_EMAIL" )
	
	if !cGetMai == cMaiDef

		DbSelectArea( 'SA2' )
		SA2->( DbSetOrder( 1 ) )
		if DbSeek( xFilial( 'SA2' ) + cGetFor + cGetLoj )
			RecLock( 'SA2', .F. )
			SA2->A2_EMAIL := cGetMai
			SA2->( MsUnlock() )
		EndIf

	EndIf
	
	RestArea( aArea )
Return ( lRet )

/*/{Protheus.doc} fValPed
Função de validação dos dados do carrinho de compras
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 20/09/2024
@return logical, lReturn
/*/
Static Function fValPed()
	
	Local lRet := .T.
	Local aCol := oBrwCar:aCols
	Local aHea := oBrwCar:aHeader
	Local nQtd := aScan( aHea, {|x| AllTrim( x[02] ) == "QUANT" } )
	Local nPrc := aScan( aHea, {|x| AllTrim( x[02] ) == "PRECO" } )
	Local nTot := aScan( aHea, {|x| AllTrim( x[02] ) == "TOTAL" } )
	
	if _cPedSol == '1'		// Quando for pedido, valida preenchimento da condição de pagamento
		lRet := iif( Empty( cGetCon ), .F., lRet )
	endif
	lRet := iif( Len( aCol ) == 0, .F., lRet )
	if _cPedSol == '1'	// Quando for pedido, valida preenchimento do fornecedor
		lRet := iif( Empty( cGetFor ) .or. Empty( cGetLoj ), .F., lRet )
	endif
	aEval( aCol, {|x| lRet := iif( ( x[nQtd] == 0 .or. x[nPrc] == 0 .or. x[nTot] == 0 ) .and. !x[Len(aHea)+1], .F., lRet ) } )
	
Return ( lRet )

/*/{Protheus.doc} fValFor
Função para validar dados do fornecedor (codigo e loja)
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 3/7/2025
@return logical, lRet
/*/
Static Function fValFor()
	
	local cReadVar := ReadVar()
	Local lRet := .T. as logical
	local cFornece := "" as character
	local cLoja    := "" as character

	if 'CGETFOR' $ Upper( cReadVar )
		cFornece := &( cReadVar )
	else
		cFornece := cGetFor
	endif

	if 'CGETLOJ' $ Upper( cReadVar )
		cLoja := &( cReadVar )
	else
		cLoja := AllTrim( cGetLoj )
	endif

	// Valida se existe o cadastro e se não está inativo
	lRet := ExistCpo( 'SA2', cFornece + cLoja, 1 )
	
	if lRet 
		cGetMai := RetField( 'SA2', 1, xFilial( 'SA2' ) + cFornece + cLoja, 'A2_EMAIL' )
		cContat := RetField( 'SA2', 1, xFilial( 'SA2' ) + cFornece + cLoja, 'A2_CONTATO' )
		oDlgCar:CCAPTION := "CARRINHO DE COMPRAS" + " - " + AllTrim( RetField( 'SA2', 1, xFilial( 'SA2' ) + cFornece + cLoja, 'A2_NOME' ) )
	EndIf
	
Return ( lRet )

/*
+-----------------+-------------------------+---------------------------------+-------------------+
| Fonte: GMPAICOM | Funcao:  fValCon        | Autor: Jean Carlos P. Saggin    |  Data: 30.07.2019 |
+-----------------+-------------------------+---------------------------------+-------------------+
| Descricao: Função para validar condição de pagamento informada                                  |
+-------------------------------------------------------------------------------------------------+
| Parametros recebidos: Nil                                                                       |
+-------------------------------------------------------------------------------------------------+
| Retorno da funcao: Nil                                                                          |
+-------------------------------------------------------------------------------------------------+  
*/
Static Function fValCon()
	
	Local lRet := ExistCpo( 'SE4', cGetCon, 1 )
	
	If lRet
		cGetDes := RetField( 'SE4', 1, xFilial( 'SE4' ) + cGetCon, 'E4_DESCRI' )
		oDlgCar:Refresh()
	EndIf
	
Return ( lRet )

/*/{Protheus.doc} FMANCAR
Valid das alterações do carrinho
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 09/09/2024
@return logical, lContinue
/*/
User Function FMANCAR()
	
	local nIndIPI  := 0 as numeric
	local lSuccess := .T. as logical
	local nQtd     := 0 as numeric
	local cReadVar := ReadVar()

	if oBrwCar:oBrowse:ColPos() == carPos( 'QUANT' )				// Se a alteração foi no campo de quantidade 
		if M->QUANT != Nil
			oBrwCar:aCols[oBrwCar:nAt][carPos( 'TOTAL' )] := M->QUANT * oBrwCar:aCols[oBrwCar:nAt][carPos('PRECO')]
			oBrwCar:aCols[oBrwCar:nAt][carPos( 'QTSEGUM' )] := ConvUM( oBrwCar:aCols[oBrwCar:nAt][carPos('C7_PRODUTO')],; 
																		&(cReadVar),;
																		0 /* nQtdSeg */,;
																		2 /* nRetQtd */ )
		EndIf 
	ElseIf oBrwCar:oBrowse:ColPos() == carPos('PRECO')			// alteração no campo do preço 
		if M->PRECO != Nil
			oBrwCar:aCols[oBrwCar:nAt][carPos( 'TOTAL' )] := oBrwCar:aCols[oBrwCar:nAt][carPos('QUANT')] * M->PRECO  
			oBrwCar:aCols[oBrwCar:nAt][carPos( 'VALSEGUM' )] := Round( oBrwCar:aCols[oBrwCar:nAt][carPos( 'TOTAL' )] / oBrwCar:aCols[oBrwCar:nAt][carPos( 'QTSEGUM' )], 2 ) 
		EndIf
	ElseIf oBrwCar:oBrowse:ColPos() == carPos( 'TOTAL' ) 			// alteração no campo do total
		if M->TOTAL != Nil
			oBrwCar:aCols[oBrwCar:nAt][carPos('PRECO')] := M->TOTAL / iif( oBrwCar:aCols[oBrwCar:nAt][carPos('QUANT')] > 0, oBrwCar:aCols[oBrwCar:nAt][carPos('QUANT')], 1 ) 
			oBrwCar:aCols[oBrwCar:nAt][carPos('VALSEGUM')] := Round( &(cReadVar) / iif( oBrwCar:aCols[oBrwCar:nAt][carPos('VALSEGUM')]  > 0, oBrwCar:aCols[oBrwCar:nAt][carPos('VALSEGUM')] , 1 ) , 2 )
		EndIf
	elseif oBrwCar:oBrowse:ColPos() == carPos( 'C7_IPI' )			// Alteração do índice de IPI
		oBrwCar:aCols[oBrwCar:nAt][carPos('C7_IPI')] := M->C7_IPI 
		nIndIPI := RetField( 'SB1', 1, FWxFilial( 'SB1' ) + oBrwCar:aCols[oBrwCar:nAt][carPos( 'C7_PRODUTO' )], 'B1_IPI' ) 
		if M->C7_IPI != nIndIPI
			if MsgYesNo( 'Gostaria de alterar a alíquota padrão de IPI do produto <b>'+ AllTrim( oBrwCar:aCols[oBrwCar:nAt][carPos('C7_DESCRI')] ) +'</b>?',; 
						'A T E N Ç Ã O !' )
				DBSelectArea( 'SB1' )
				SB1->( DBSetOrder( 1 ) )
				if SB1->(DBSeek( FWxFilial( 'SB1' ) + oBrwCar:aCols[oBrwCar:nAt][carPos('C7_PRODUTO')] )) 
					RecLock( 'SB1', .F. )
					SB1->B1_IPI := M->C7_IPI
					SB1->( MsUnlock() )
				else
					lSuccess := .F.
				endif
			endif
		endif
	elseif oBrwCar:oBrowse:ColPos() == carPos( 'QTSEGUM' ) 
	
		nQtd := ConvUM( oBrwCar:aCols[oBrwCar:nAt][carPos('C7_PRODUTO')],; 
							&(cReadVar),;
							&(cReadVar) /* nQtdSeg */,;
							1 /* nRetQtd */ )
		
		// AJusta quantidade conforme fator de conversão
		oBrwCar:aCols[oBrwCar:nAt][carPos('QUANT')]    := nQtd
		// Atualiza valor total da linha do produto 
		oBrwCar:aCols[oBrwCar:nAt][carPos('TOTAL')]    := nQtd * oBrwCar:aCols[oBrwCar:nAt][carPos('PRECO')]
		// Atualiza valor unitário da segunda unidade de medida
		oBrwCar:aCols[oBrwCar:nAt][carPos('VALSEGUM')] := oBrwCar:aCols[oBrwCar:nAt][carPos('TOTAL')] / &(cReadVar)
	
	elseif oBrwCar:oBrowse:ColPos() == carPos( 'VALSEGUM' )
 
		oBrwCar:aCols[oBrwCar:nAt][carPos('TOTAL')] := &( cReadVar ) * oBrwCar:aCols[oBrwCar:nAt][carPos('QTSEGUM')] 
		oBrwCar:aCols[oBrwCar:nAt][carPos('PRECO')] := oBrwCar:aCols[oBrwCar:nAt][carPos('TOTAL')] / oBrwCar:aCols[oBrwCar:nAt][carPos('QUANT')]

	EndIf
	
	fChgCar()
	
Return ( lSuccess )

/*/{Protheus.doc} fChgCar
Recalcula dados do grid quando houver alterações
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 09/09/2024
/*/
Static Function fChgCar()
	
	local nX       := 0 as numeric
	local nValTot  := 0 as numeric
	local nFrete   := 0 as numeric
	local nPercent := 0 as numeric
	local nFreteIt := 0 as numeric
	local nValIPI  := 0 as numeric
	local nDescRat := 0 as numeric
	local nPercIte := 0 as numeric
	local cReadVar := Upper(ReadVar())
	
	// Valida se existe conteúdo no aCols antes de prosseguir
	nTotPed := 0
	if oBrwCar != Nil .and. Len( oBrwCar:aCols ) > 0

		nTot1UN := 0
		nTot2UN := 0
		for nX := 1 to len( oBrwCar:aCols )
			if ! oBrwCar:aCols[nX][len(oBrwCar:aHeader)+1]
				if 'TOTAL' $ cReadVar .and. oBrwCar:nAt == nX
					nValTot += &( cReadVar )
				else
					nValTot += oBrwCar:aCols[nX][carPos('TOTAL')] 
				endif
				if 'C7_IPI' $ cReadVar .and. oBrwCar:nAt == nX
					nValIPI += Round((&(cReadVar)/100)*oBrwCar:aCols[nX][carPos('TOTAL')],2)
				else
					nValIPI += Round((oBrwCar:aCols[nX][carPos('C7_IPI')]/100) * oBrwCar:aCols[nX][carPos('TOTAL')],2) 
				endif

				// Atualiza totalizadores quantitativos por unidade de medida
				nTot1UN += iif( 'QUANT' $ cReadVar .and. oBrwCar:nAt == nX, &(cReadVar), oBrwCar:aCols[nX][carPos('QUANT')] )
				nTot2UN += iif( 'QTSEGUM' $ cReadVar .and. oBrwCar:nAt == nX, &(cReadVar), oBrwCar:aCols[nX][carPos('QTSEGUM')] )

			endif
		next nX

		if carPos( 'C7_VALFRE' ) > 0
			if ! lPrice
				nPercent := nPerFre/100
				nGetFre  := Round( nValTot * (nPerFre/100), 2)
			else
				nPercent := nGetFre / nValTot
				nPerFre  := Round( nPercent * 100, 2)
			endif
			aEval( oBrwCar:aCols, {|x| nFreteIt := Round(x[carPos('TOTAL')]*nPercent,2),; 
									x[carPos('C7_VALFRE')] := nFreteIt,;
									nFrete += nFreteIt } )
			// Se ficou alguma diferença residual em virtude do arredondamento, ajusta no último item
			if nGetFre != nFrete 
				oBrwCar:aCols[len(oBrwCar:aCols)][carPos('C7_VALFRE')] += nGetFre - nFrete
			endif
		endif
		
		if carPos( 'C7_VLDESC' ) > 0	// Quando existir campo do valor de desconto no browse, faz o rateio do valor informado
			nDescRat := 0 
			for nX := 1 to len( oBrwCar:aCols )
				nPercIte := oBrwCar:aCols[nX][carPos('TOTAL')] / nValTot
				oBrwCar:aCols[nX][carPos( 'C7_VLDESC' )] := Round( iif( nX == len(oBrwCar:aCols), nDescont - nDescRat, nDescont * nPercIte ), TAMSX3('C7_VLDESC')[2] )
				nDescRat += oBrwCar:aCols[nX][carPos( 'C7_VLDESC' )]				
			next nX
		endif

		nTotPed := nValTot + nValIPI + nGetFre - nDescont
		oBrwCar:oBrowse:Refresh()
		oTotal:Refresh()
		oTot1UN:Refresh()
		oTot2UN:Refresh()

		dataProdUpd( oBrwCar, cCbo )

		// Executa opção de salvamento de dados apenas quando chamada não partir da rotina de recálculo  de índices de produtos
		// (lFlush=.F. na 1a chamada: grava as duas partes em memoria e so persiste em disco 1 vez, no final)
		saveData( 'carrinho', aCarCom, aHeaCar, .F. /* lFlush */ )
		saveData( 'carrinho_filial', aCarFil, aHeaCar )

		oBrwPro:oBrowse:Refresh()
	EndIf
	
Return ( Nil )

/*/{Protheus.doc} fShowEm
Função para exibir empenhos do produto
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 21/06/2024
@param cProduto, character, ID do produto
/*/
Static Function fShowEm( cProduto )
	
	local cDescricao := AllTrim( RetField( 'SB1', 1, FWxFilial( 'SB1' ) + cProduto, 'B1_DESC' ) )
	local lEndereco  := AllTrim( RetField( 'SB1', 1, FWxFilial( 'SB1' ) + cProduto, 'B1_LOCALIZ' ) ) == 'S' .and.; 
						AllTrim( SuperGetMv( 'MV_LOCALIZ',,'N' ) ) == 'S'
	local oDlgEmp    := TDialog():New( 0, 0, 500, 900,'Empenhos do Produto '+ cDescricao,,,,,CLR_BLACK,CLR_WHITE,,,.T.)
	local oBrowse    as object
	local aColumns   := {} as array
	local bOk        := {|| oDlgEmp:End() }
	local aButtons   := {} as array
	local bCancel    := {|| oDlgEmp:End() }
	local bInit      := {|| EnchoiceBar( oDlgEmp, bOk, bCancel,,aButtons ) }
	
	aAdd( aColumns, FWBrwColumn():New() )
	aColumns[len(aColumns)]:SetTitle( 'Número' )
	aColumns[len(aColumns)]:SetSize( TAMSX3( 'DC_PEDIDO' )[1] )
	aColumns[len(aColumns)]:SetType( 'C' )
	aColumns[len(aColumns)]:SetPicture( "@!" )
	aColumns[len(aColumns)]:SetData( {|| QRYEMP->NUMERO } )

	aAdd( aColumns, FWBrwColumn():New() )
	aColumns[len(aColumns)]:SetTitle( 'Item' )
	aColumns[len(aColumns)]:SetSize( TAMSX3( 'DC_ITEM' )[1] )
	aColumns[len(aColumns)]:SetType( 'C' )
	aColumns[len(aColumns)]:SetPicture( "@!" )
	aColumns[len(aColumns)]:SetData( {|| QRYEMP->ITEM } )

	aAdd( aColumns, FWBrwColumn():New() )
	aColumns[len(aColumns)]:SetTitle( 'Quant.' )
	aColumns[len(aColumns)]:SetSize( TAMSX3( 'DC_QUANT' )[1] )
	aColumns[len(aColumns)]:SetType( 'N' )
	aColumns[len(aColumns)]:SetPicture( GetSX3Cache( 'DC_QUANT', 'X3_PICTURE' ) )
	aColumns[len(aColumns)]:SetData( {|| QRYEMP->QUANT } )
	aColumns[len(aColumns)]:SetAlign( 2 )

	aAdd( aColumns, FWBrwColumn():New() )
	aColumns[len(aColumns)]:SetTitle( 'Tipo' )
	aColumns[len(aColumns)]:SetSize( 20 )
	aColumns[len(aColumns)]:SetType( 'C' )
	aColumns[len(aColumns)]:SetPicture( '@x' )
	aColumns[len(aColumns)]:SetData( {|| iif( QRYEMP->TIPO == '1', 'Pedido', 'Ordem de Produção' ) } )

	aAdd( aColumns, FWBrwColumn():New() )
	aColumns[len(aColumns)]:SetTitle( 'Armazém' )
	aColumns[len(aColumns)]:SetSize( TAMSX3( 'DC_LOCAL' )[1] )	
	aColumns[len(aColumns)]:SetType( 'C' )
	aColumns[len(aColumns)]:SetPicture( '@!' )
	aColumns[len(aColumns)]:SetData( {|| QRYEMP->ARMAZEM } )
	
	// Exibe coluna do endereço apenas quando o sistema estiver controlando endereçamento do produto
	if lEndereco		
		aAdd( aColumns, FWBrwColumn():New() )
		aColumns[len(aColumns)]:SetTitle( 'Endereço' )
		aColumns[len(aColumns)]:SetSize( TAMSX3( 'DC_LOCALIZ' )[1] )
		aColumns[len(aColumns)]:SetType( 'C' )
		aColumns[len(aColumns)]:SetPicture( '@!' )
		aColumns[len(aColumns)]:SetData( {|| QRYEMP->ENDERECO } )
	endif

	aAdd( aColumns, FWBrwColumn():New() )
	aColumns[len(aColumns)]:SetTitle( 'Data Empenho' )
	aColumns[len(aColumns)]:SetSize( TAMSX3( 'C9_DATALIB' )[1] )
	aColumns[len(aColumns)]:SetType( 'D' )
	aColumns[len(aColumns)]:SetPicture( '@D' )
	aColumns[len(aColumns)]:SetData( {|| StoD(QRYEMP->DATAEMP) } )

	aAdd( aColumns, FWBrwColumn():New() )
	aColumns[len(aColumns)]:SetTitle( 'Produto Pai' )
	aColumns[len(aColumns)]:SetSize( TAMSX3( 'C2_PRODUTO' )[1] )
	aColumns[len(aColumns)]:SetType( 'C' )
	aColumns[len(aColumns)]:SetPicture( '@!' )
	aColumns[len(aColumns)]:SetData( {|| QRYEMP->PRODPAI } )

	aAdd( aColumns, FWBrwColumn():New() )
	aColumns[len(aColumns)]:SetTitle( 'Desc.Pr.Pai' )
	aColumns[len(aColumns)]:SetSize( TAMSX3( 'B1_DESC' )[1] )
	aColumns[len(aColumns)]:SetType( 'C' )
	aColumns[len(aColumns)]:SetPicture( '@!' )
	aColumns[len(aColumns)]:SetData( {|| AllTrim( QRYEMP->DESCRICAO ) } )

	// Configura browse para exibição dos dados
	oBrowse := FWBrowse():New( oDlgEmp )
	oBrowse:SetAlias( 'QRYEMP' )
	oBrowse:SetDataQuery()
	oBrowse:DisableReport()
	oBrowse:DisableConfig()
	oBrowse:SetQuery( getQrEmp( cProduto, lEndereco ) )
	oBrowse:SetColumns( aColumns )
	oBrowse:Activate()

	oDlgEmp:Activate(,,,.T. /* lCentered */, {|| .T. },,bInit )
	
Return ( Nil )

/*/{Protheus.doc} getQrEmp
Retorna query para análise dos empenhos do produto conforme configurações 
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 21/06/2024
@param cProduto, character, ID do produto
@param lEndereco, character, indica se o produto utiliza enderecamento
@return character, cQuery
/*/
static function getQrEmp( cProduto, lEndereco )
	local cQuery := "" as character
	
	if lEndereco
		// Busca empenhos do produto quando utiliza controle de endereço
		cQuery := "SELECT DC_PEDIDO NUMERO, DC_ITEM ITEM, DC_QUANT QUANT, CASE DC_ORIGEM WHEN 'SC6' THEN '1' ELSE '2' END TIPO, "
		cQuery += "       DC_LOCAL ARMAZEM, DC_LOCALIZ ENDERECO, COALESCE( C2.C2_EMISSAO, C9.C9_DATALIB ) DATAEMP, "
		cQuery += "       COALESCE( C2.C2_PRODUTO, '"+ Space( TAMSX3('C2_PRODUTO')[1] ) +"' ) PRODPAI, "
		cQuery += "       COALESCE( B1.B1_DESC, '"+ Space( TAMSX3( 'B1_DESC' )[1] ) +"' ) DESCRICAO "
		cQuery += "FROM "+ RetSqlName( 'SDC' ) +" DC "
		
		// Liga com tabela de OPs
		cQuery += "LEFT JOIN "+ RetSqlName( 'SC2' ) +" C2 "
		cQuery += " ON C2.C2_FILIAL = '"+ FWxFilial( 'SC2' ) +"' "
		// Quando for Oracle, utiliza | para concatenar
		if TCGetDB() == 'ORACLE'
			cQuery += "AND C2.C2_NUM || C2.C2_ITEM || C2.C2_SEQUEN = DC.DC_OP "
		else
			cQuery += "AND CONCAT(C2.C2_NUM, C2.C2_ITEM, C2.C2_SEQUEN ) = DC.DC_OP "
		endif
		cQuery += "AND C2.D_E_L_E_T_ = ' ' "

		cQuery += "LEFT JOIN "+ RetSqlName( 'SB1' ) +" B1 "
		cQuery += " ON B1.B1_FILIAL  = '"+ FWxFilial( 'SB1' ) +"' "
		cQuery += "AND B1.B1_COD     = C2.C2_PRODUTO "
		cQuery += "AND B1.D_E_L_E_T_ = ' ' "

		// Liga com SC9
		cQuery += "LEFT JOIN "+ RetSqlName( 'SC9' ) +" C9 "
		cQuery += " ON C9.C9_FILIAL  = '"+ FWxFilial( 'SC9' ) +"' "
		cQuery += "AND C9.C9_PEDIDO  = DC.DC_PEDIDO "
		cQuery += "AND C9.C9_ITEM    = DC.DC_ITEM "
		cQuery += "AND C9.C9_PRODUTO = DC.DC_PRODUTO "
		cQuery += "AND C9.D_E_L_E_T_ = ' ' "

		cQuery += "WHERE DC.DC_FILIAL  = '"+ FWxFilial( 'SDC' ) +"' "
		cQuery += "  AND DC.DC_PRODUTO = '"+ cProduto +"' "
		cQuery += "  AND DC.D_E_L_E_T_ = ' ' "

	else
		// Query para buscar empenhos do produto quando não há controle de endereçamento
		cQuery := "SELECT C9.C9_PEDIDO NUMERO, C9.C9_ITEM ITEM, C9.C9_QTDLIB QUANT, '1' TIPO, C9.C9_LOCAL ARMAZEM, "
		cQuery += "       '"+ Space( TAMSX3( 'DC_LOCALIZ' )[1] ) +"' ENDERECO, C9.C9_DATALIB DATAEMP, "
		cQuery += "       '"+ Space( TAMSX3( 'C2_PRODUTO' )[1] ) +"' PRODPAI, '"+ Space( TAMSX3( 'B1_DESC' )[1] ) +"' DESCRICAO "
		cQuery += "FROM "+ RetSqlName( 'SC9' ) +" C9 "
		cQuery += "WHERE C9.C9_FILIAL   = '"+ FWxFilial( 'SC9' ) +"' "
		cQuery += "  AND C9.C9_PRODUTO  = '"+ cProduto +"' "
		cQuery += "  AND C9.C9_BLEST    = '  ' "
		cQuery += "  AND C9.C9_BLCRED   = '  ' "
		cQuery += "  AND C9.D_E_L_E_T_  = ' ' "
		cQuery += "UNION ALL "
		cQuery += "SELECT LEFT(D4_OP,6) NUMERO, RIGHT(LEFT(D4_OP,8),2) ITEM, D4_QUANT QUANT, '2' TIPO, D4_LOCAL ARMAZEM, ' ' ENDERECO, "
		cQuery += "       D4.D4_DATA DATAEMP, C2.C2_PRODUTO PRODPAI, B1.B1_DESC DESCRICAO "
		cQuery += "FROM "+ RetSqlName( 'SD4' ) +" D4 "
		cQuery += "INNER JOIN "+ RetSqlName( 'SC2' ) +" C2 "
		cQuery += " ON C2.C2_FILIAL  = '"+ FWxFilial( 'SC2' ) +"' "
		if TCGetDB() == 'ORACLE'	// Quando for Oracle, utiliza | para concatenar
			cQuery += "AND C2.C2_NUM || C2.C2_ITEM || C2.C2_SEQUEN = D4.D4_OP "
		else
			cQuery += "AND CONCAT(C2.C2_NUM, C2.C2_ITEM, C2.C2_SEQUEN ) = D4.D4_OP "
		endif
		cQuery += "AND C2.D_E_L_E_T_ = ' ' "

		// Cadastro de produtos
		cQuery += "INNER JOIN "+ RetSqlName( 'SB1' ) +" B1 "
		cQuery += " ON B1.B1_FILIAL  = '"+ FWxFilial( 'SB1' ) +"' "
		cQuery += "AND B1.B1_COD     = C2.C2_PRODUTO "
		cQuery += "AND B1.D_E_L_E_T_ = ' ' "

		cQuery += "WHERE D4.D4_FILIAL  = '"+ FWxFilial( 'SD4' ) +"' "
		cQuery += "  AND D4.D4_COD     = '"+ cProduto +"' "
		cQuery += "  AND D4.D4_QUANT   > 0 "
		cQuery += "  AND D4.D_E_L_E_T_ = ' ' "
	endif

return cQuery 

/*/{Protheus.doc} GMPCACLA
Função para desfazer quantidade pendente a classificar nos pedidos de compra quando a informação não condiz com a realidade 
das pré-notas pendentes no sistema
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 29/03/2021
/*/
user function GMPCACLA()

	local aArea     := GetArea()
	local nQtdACla  := 0
	local nRealACla := 0

	ConOut( basicCon() +'Iniciando rotina de analise de pedidos de compra com saldo pendente de classificação...'  )

	DBSelectArea( 'SC7' )
	SC7->( DBSetOrder( 15 ) )	// C7_FILIAL + C7_ENCER + C7_PRODUTO + DTOS(C7_EMISSAO)
	if SC7->( DBSeek( FWxFilial( 'SC7' ) + Space( TAMSX3( 'C7_ENCER' )[1] ) ) )
		
		DBSelectArea( 'SD1' )
		SD1->( DBSetOrder( 22 ) )	// D1_FILIAL + D1_PEDIDO + D1_ITEMPC

		while !SC7->( EOF() ) .and. SC7->C7_FILIAL + SC7->C7_ENCER == FWxFilial( 'SC7' ) + Space( TAMSX3( 'C7_ENCER' )[1] )

			// Quantidade pendente a classificar
			if SC7->C7_QTDACLA > 0
				
				ConOut( basicCon() + 'Analisando pedido ['+ SC7->C7_NUM +'] produto ['+ AllTrim( SC7->C7_PRODUTO ) +'] Classificar: '+ AllTrim( Transform( SC7->C7_QTDACLA, '@E 999,999.99' ) ) )

				nQtdACla  := SC7->C7_QTDACLA
				nRealACla := 0

				// Verifica se encontra alguma pré-nota lançada para o produto
				if SD1->( DBSeek( FWxFilial( 'SD1' ) + SC7->C7_NUM + SC7->C7_ITEM ) )
					
					// Percorre os itens das pré-notas de entrada para o produto e verifica quais ainda não foram classificadas
					while !SD1->( EOF() ) .and. SD1->D1_FILIAL + SD1->D1_PEDIDO + SD1->D1_ITEMPC == FWxFilial( 'SD1' ) + SC7->C7_NUM + SC7->C7_ITEM

						// Verifica se a pré-nota já foi classificada, se não foi, soma o valor na quantidade real a classificar
						if Empty( SD1->D1_TES )
							nRealACla += SD1->D1_QUANT
						endif

						SD1->( DBSkip() )
					enddo
 
				endif

				ConOut( basicCon() + 'Pedido ['+ SC7->C7_NUM +'] produto ['+ AllTrim( SC7->C7_PRODUTO ) +'] Qtde Real a Classificar: '+ AllTrim( Transform( nRealACla, '@E 999,999.99' ) ) )

				// Atualiza quantidade real a classificar conforme informações da SD1
				if nRealACla != nQtdACla

					ConOut( basicCon() + 'Pedido ['+ SC7->C7_NUM +'] produto ['+ AllTrim( SC7->C7_PRODUTO ) +'] Nova quantidade a classificar: '+ AllTrim( Transform( nRealACla, '@E 999,999.99' ) ) )
					RecLock( "SC7", .F. )
					SC7->C7_QTDACLA := nRealACla
					SC7->( MsUnlock() )
				endif

			endif
			
			SC7->( DBSkip() )

		enddo

	endif

	ConOut( basicCon() +'Fim da rotina de analise de pedidos de compra pendentes de classificacao...'  )

	restArea( aArea )  

return ( Nil )

/*/{Protheus.doc} basicCon
Função para retornar conteúdo default para exibição via controle através de conout
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 29/03/2021
@return character, cBasicInfo
/*/
static function basicCon()
return ( 'GMPCACLA - '+ DtoC( Date() ) +' - '+ Time() +': ' )

/*/{Protheus.doc} A2LTMCHG
FUnção de validação da alteração do campo do Lead-Time do Fornecedor
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 6/28/2022
@return logical, lRet
/*/
static function A2LTMCHG()
	
	local lRet := .T. as logical

	if FORTMP->A2_X_LTIME < 0
		lRet := .F.
	else
		DBSelectArea( 'SA2' )
		SA2->( DBSetOrder( 1 ) )		// A2_FILIAL + A2_COD + A2_LOJA
		if SA2->( DBSeek( FWxFilial( 'SA2' ) + FORTMP->A2_COD + FORTMP->A2_LOJA ) )
			RecLock( 'SA2', .F. )
			SA2->A2_X_LTIME := FORTMP->A2_X_LTIME
			SA2->( MsUnlock() )

			Processa( {|lEnd| fLoadInf(,,@lEnd) }, 'Aguarde!','Executando filtro de produtos...', .T. )
		endif
	endif

return lRet

/*/{Protheus.doc} getFullName
Função para retornar nome completo do usuário com base no código
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 11/12/2023
@param cUser, character, codigo do usuário
@return character, cUsrFullName
/*/
static function getFullName( cUser )
return UsrFullName(cUser)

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

/*/{Protheus.doc} getOptions
Retorna opções de justificativa para os eventos do sistema
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 11/04/2024
@return array, aOptions
/*/
static function getOptions()
	local aOptions := {} as array
	aAdd( aOptions, { '001', 'Produto não faz parte do MRP', 'FREMMRP()', .F. } )
	aAdd( aOptions, { '002', 'Produto foi ou será descontinuado', 'FPRDDES()', .F. } )
	aAdd( aOptions, { '003', 'Produto comprado apenas sob demanda', 'FPRDDEM()', .F. } )
	aAdd( aOptions, { '004', 'Reprogramar entrega para...', 'FREPENT()', .T. } )
	aAdd( aOptions, { '005', 'Ignorar necessidade de compra até...', 'FIGNORE()', .T. } )
	aAdd( aOptions, { '006', 'Colocar produto no carrinho', 'FADDCAR()', .F. } )
	aAdd( aOptions, { '007', 'Compra não será mais atendida', 'FCANPED()', .T. } )
	aAdd( aOptions, { '008', 'Ignorar dessa vez', '.T.', .F. } )
return aOptions

/*/{Protheus.doc} btnStyle
Função para definição de estilo CSS para botoes
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 19/06/2024
@return character, cStyle
/*/
static function btnStyle()
	local cStyle := "" as character
	cStyle := "QPushButton {"
	cStyle += " border-style: outset;"
	cStyle += " border-width: 2px;"
	cStyle += " border: 1px solid #C0C0C0;"
	cStyle += " border-radius: 2px;"
	cStyle += " border-color: #C0C0C0;"
	cStyle += " font: 10px Calibri;"
	cStyle += " text-align: center"
	cStyle += "}"
	cStyle += "QPushButton:pressed {"
	cStyle += " background-color: #e6e6f9;"
	cStyle += " border-style: inset;"
	cStyle += "}"
return cStyle

/*/{Protheus.doc} lookData
Função para abertura de caixa de pesquisa
@type function
@version 1.0
@author Jean Carlos P. Saggin
@since 19/06/2024
@param cInit, character, filtro já aplicado, se existir
@return character, cText
/*/
static function lookData( cInit )
	local cLook   := "" as character
	local oLookDlg      as object
	local oGetLook      as object
	local oBtnOk   as object
	
	default cInit := ""

	cLook := PADR( cInit, 200, ' ' )
	oLookDlg := TDialog():New( 0, 0, 60,300,'Digite uma expressão de busca...',,,,,CLR_BLACK,CLR_WHITE,,,.T.)
	oLookDlg:lEscClose := .F.
	oGetLook := TGet():New( 10,04, {|u| if(PCount()==0,cLook,cLook:=u)},oLookDlg,120,011,"@x",,0,,,.F.,,.T.,,.F.,,.F.,.F.,,.F.,.F.,,'cLook',,,, )
	oBtnOk   := TButton():New( 10, 126, "Ok",oLookDlg,{|| oLookDlg:End() }, 16, 12,,,.F.,.T.,.F.,,.F.,,,.F. )
	oLookDlg:Activate(,,,.T., {|| .T. },,{|| Nil })
return cLook

/*/{Protheus.doc} lookData
Função para abertura de caixa de pesquisa
@type function
@version 1.0
@author Jean Carlos P. Saggin
@since 19/06/2024
@param aFiltros, array, filtros atuais
@return character, cText
/*/
static function prodFilter( aFiltros, lManual, lTrad )
	
	local oLookDlg      as object
	local oContainer    as object
	local oGetLook      as object
	local oBtnTypes     as object
	local oGetFor       as object
	local _cTypes       := "" as character
	local oGetGrp       as object
	local oGetProd 		as object
	local oLoja         as object
	local lCancel       := .F. as logical
	local oGetGpTp      as object
	local oBtnFil       as object
	local nLinFil       := 135 as numeric
	local aIASav        := {} as array
	local aRotSav       := {} as array
	local oBtnRot       as object

	default lManual := .F.
	default lTrad   := .F.

	_aFilters := aClone( aFiltros )
	_cTypes   := _aFilters[2]
	
	// Apenas acessa recuperação de filtros quando tipo da variável for lógico
	if Type( 'lFilFirst' ) == 'L'
		if lFilFirst .and. File(U_JSPATHSV()) .and. aConfig[29] == 'S'
			lFilFirst := .F.
			if MsgYesNo( 'Foi identificado que existe processo de compra em andamento, deseja restaurá-lo? Se disser que "não", o processo será eliminado.',;
				'A T E N Ç Ã O ! ' )
				_aFilters := loadSaved( 'filters' )
				aIASav    := loadSaved( 'filtro_ia' )
				if len( aIASav ) == 2 .and. Type( 'cAIWhere' ) == 'C' .and. iaAtiva()
					cAITexto := aIASav[1]
					cAIWhere := aIASav[2]
				endif
				aRotSav   := loadSaved( 'rotulos' )
				if len( aRotSav ) == 3 .and. Type( 'aFilRot' ) == 'A' .and. ValType( aRotSav[1] ) == 'L' .and.;
				   ValType( aRotSav[2] ) == 'A' .and. ValType( aRotSav[3] ) == 'L'
					aFilRot := aRotSav
				endif
				_aFil     := loadSaved( 'filiais' )
				aCarCom   := loadSaved( 'carrinho' )
				// Atualiza grid de fornecedores após restaurar carrinho de compras
				aEval( aCarCom, {|x| checkForn( x[carPos('C7_FORNECE')], x[carPos('C7_LOJA')] ) } )
				oBrwFor:UpdateBrowse()
				aCarFil   := loadSaved( 'carrinho_filial' )
				// Processo retomado com a entrega centralizada da compra multi-filial (MV_X_PNC23): reúne na filial corrente as
				// linhas do carrinho que tenham sido separadas por filial
				if entCent()
					cenCar()
				endif
				return _aFilters
			else
				// Elimina arquivo temporário para usuário dar início em um novo processo
				fErase( U_JSPATHSV() )
			endif
		else
			lFilFirst := .F.
		endif
	endif
	
	// Filtro por IA (MV_X_PNC21): campo de texto livre no lugar dos campos tradicionais. Não se aplica ao
	// recálculo de índices (GMINDPRO), que não utiliza a expressão gerada pela IA
	if ! lTrad .and. iaAtiva() .and. ! isInCallStack( 'U_GMINDPRO' ) .and. Type( 'cAIWhere' ) == 'C'
		return aiFilDlg( aFiltros )
	endif

	oLookDlg := FWDialogModal():New()
	oLookDlg:SetEscClose( .F. )
	oLookDlg:SetTitle( 'Filtro de Seleção de Produtos' )
	oLookDlg:SetSubTitle( 'Defina os filtros para análise de compra dos produtos...' )
	oLookDlg:SetSize( 300, 200 )
	oLookDlg:CreateDialog()
	oLookDlg:AddCloseButton( {|| lCancel := .T., _aFilters := aClone(aFiltros), _aFilters[len(_aFilters)] := lCancel, oLookDlg:DeActivate() }, "Cancelar" )
	oLookDlg:AddOkButton( {|| iif( lManual .or. valFilPro( _aFilters ), oLookDlg:DeActivate(), Nil ), _aFilters[len(_aFilters)] := lCancel, saveData( 'filters', _aFilters ) }, "Ok" )
	oContainer := TPanel():New( ,,, oLookDlg:getPanelMain() )
	oContainer:Align := CONTROL_ALIGN_ALLCLIENT

	oGetLook  := TGet():New( 10,04, {|u| if(PCount()==0,_aFilters[1],_aFilters[1]:=u)},oContainer,110,012,"@!",,0,,,.F.,,.T.,,.F.,,.F.,.F.,,.F.,.F.,,'_aFilters[1]',,,,.T.,.F.,,'Expressão de filtro por nome', 1 )
	oGetTypes := TGet():New( 35,04, {|u| if(PCount()==0,_cTypes,_cTypes:=u)},oContainer,100,012,"@x",,0,,,.F.,,.T.,,.F.,,.F.,.F.,,.F.,.F.,,'_cTypes',,,,.T.,.F.,,'Tipos de Produtos', 1 )
	oGetTypes:bWhen := {|| .F. }
	oBtnTypes := tBitmap():New( 43, 106, 12, 12,,"painel_compras_lupa.png", .T., oContainer,{|| _cTypes := U_JSPAITYP( _cTypes ),;
																						_aFilters[2] := _cTypes }, NIL, .F., .F., NIL, NIL, .F., NIL, .T., NIL, .F.)
	oGetFor   := TGet():New( 60,04, {|u| if(PCount()==0,_aFilters[3],_aFilters[3]:=u)},oContainer,70,012,"@!",,0,,,.F.,,.T.,,.F.,,.F.,.F.,,.F.,.F.,,'_aFilters[3]',,,,.T.,.F.,,'Fornecedor', 1 )
	oGetFor:cF3 := "SA2"

	oLoja     := TGet():New( 60,86, {|u| if(PCount()==0,_aFilters[6],_aFilters[6]:=u)},oContainer,40,012,"@!",,0,,,.F.,,.T.,,.F.,,.F.,.F.,,.F.,.F.,,'_aFilters[6]',,,,.T.,.F.,,'Loja', 1 )

	oGetGrp   := TGet():New(85,04, {|u| if(PCount()==0,_aFilters[4],_aFilters[4]:=u)},oContainer,70,012,"@x",,0,,,.F.,,.T.,,.F.,,.F.,.F.,,.F.,.F.,,'_aFilters[4]',,,,.T.,.F.,,'Grupo Produto', 1 )
	oGetGrp:cF3 := GetSX3Cache( cFdGroup, 'X3_F3' )

	oGetProd   := TGet():New(110,04, {|u| if(PCount()==0,_aFilters[5],_aFilters[5]:=u)},oContainer,80,012,"@x",,0,,,.F.,,.T.,,.F.,,.F.,.F.,,.F.,.F.,,'_aFilters[5]',,,,.T.,.F.,,'Produto', 1 )
	oGetProd:cF3 := GetSX3Cache( 'A5_PRODUTO', 'X3_F3' )

	// Se existir o campo, utiliza o mesmo como filtro no relatório
	if SB1->( FieldPos( 'B1_XGPTP' ) ) > 0
		oGetGpTp := TGet():New(135,04, {|u| if(PCount()==0,_aFilters[7],_aFilters[7]:=u)},oContainer,80,012,"@x",,0,,,.F.,,.T.,,.F.,,.F.,.F.,,.F.,.F.,,'_aFilters[7]',,,,.T.,.F.,,'Grupo Tabela Preço', 1 )
		if ! Empty( GetSX3Cache( 'B1_XGPTP', 'X3_F3' ) )
			oGetGpTp:cF3 := GetSX3Cache( 'B1_XGPTP', 'X3_F3' )
		endif
		nLinFil := 160
	endif

	// Botão para seleção de filiais, logo abaixo do último campo de filtro
	oBtnFil := TButton():New( nLinFil, 04, "Filiais (Multi-filial)", oContainer, {|| _aFil := userFil( _aFil ) }, 80, 20,,,.F.,.T.,.F.,,.F.,,,.F. )

	// Seleção dos rótulos a considerar (não existe no recálculo de índices - GMINDPRO)
	if Type( 'aFilRot' ) == 'A'
		oBtnRot := TButton():New( nLinFil + 25, 04, "Rótulos", oContainer, {|| aFilRot := rotFiltro( aFilRot ), saveData( 'rotulos' ) }, 80, 20,,,.F.,.T.,.F.,,.F.,,,.F. )
	endif

	oLookDlg:Activate()

	// Filtro tradicional confirmado: descarta o filtro por IA aplicado anteriormente
	if ! _aFilters[len(_aFilters)] .and. Type( 'cAIWhere' ) == 'C' .and. ! Empty( cAIWhere )
		cAIWhere := ""
		saveData( 'filtro_ia' )
	endif

return _aFilters

/*/{Protheus.doc} aiFilDlg
Tela do filtro de produtos por IA (MV_X_PNC21): campo de texto livre, no lugar dos campos tradicionais, em que o
usuário descreve com suas palavras quais produtos deseja analisar. A IA converte a descrição em filtro SQL
(U_JSAIFLT) e o motor de cálculo do painel calcula normalmente a necessidade de compra dos produtos filtrados
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 26/09/2026
@param aFiltros, array, filtros atuais (restaurados em caso de cancelamento)
@return array, _aFilters
/*/
static function aiFilDlg( aFiltros )

	local oDlgIA    as object
	local oPanIA    as object
	local oSayIA    as object
	local oMemo     as object
	local oBtnFil   as object
	local oBtnTrad  as object
	local lIrTrad   := .F. as logical
	local oBtnRot   as object
	local cLblIA    := 'Descreva, com suas palavras, quais produtos deseja analisar. Ex.: "chapas MDF 15mm da Fibraplac '+;
					   'com estoque abaixo do mínimo" ou "matérias-primas de giro crítico".' as character

	oDlgIA := FWDialogModal():New()
	oDlgIA:SetEscClose( .F. )
	oDlgIA:SetTitle( 'Filtro de Seleção de Produtos' )
	oDlgIA:SetSubTitle( 'Descreva o filtro desejado e a IA fará a seleção dos produtos...' )
	oDlgIA:SetSize( 300, 200 )
	oDlgIA:CreateDialog()
	oDlgIA:AddCloseButton( {|| _aFilters := aClone( aFiltros ), _aFilters[len(_aFilters)] := .T., oDlgIA:DeActivate() }, "Cancelar" )
	oDlgIA:AddOkButton( {|| aiFilOk( oDlgIA ) }, "Ok" )
	oPanIA := TPanel():New( ,,, oDlgIA:getPanelMain() )
	oPanIA:Align := CONTROL_ALIGN_ALLCLIENT

	oSayIA   := TSay():New( 04, 04, {|| cLblIA }, oPanIA,,,,,,.T.,,,190,30 )
	oMemo    := TMultiGet():New( 36, 04, {|u| txtIA( u, PCount() ) }, oPanIA, 190, 100,,,,,, .T. /* lPixel */ )
	oBtnFil  := TButton():New( 142, 04, "Filiais (Multi-filial)", oPanIA, {|| _aFil := userFil( _aFil ) }, 80, 20,,,.F.,.T.,.F.,,.F.,,,.F. )
	oBtnTrad := TButton():New( 142, 90, "Usar filtro tradicional", oPanIA, {|| lIrTrad := .T., _aFilters := aClone( aFiltros ), oDlgIA:DeActivate() }, 90, 20,,,.F.,.T.,.F.,,.F.,,,.F. )
	oBtnRot  := TButton():New( 166, 04, "Rótulos", oPanIA, {|| aFilRot := rotFiltro( aFilRot ), saveData( 'rotulos' ) }, 80, 20,,,.F.,.T.,.F.,,.F.,,,.F. )

	oDlgIA:Activate()

	// Usuário preferiu os campos tradicionais de filtro
	if lIrTrad
		_aFilters := prodFilter( aFiltros, .F., .T. )
	endif

return _aFilters

/*/{Protheus.doc} txtIA
Bloco de leitura/gravação do campo de texto do filtro por IA
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 26/09/2026
@param xValue, variant, conteúdo digitado
@param nParams, numeric, quantidade de parâmetros recebidos pelo bloco (0 = leitura)
@return character, cAITexto
/*/
static function txtIA( xValue, nParams )
	if nParams > 0
		cAITexto := xValue
	endif
return cAITexto

/*/{Protheus.doc} iaAtiva
Indica se o filtro de produtos por IA está ligado no ambiente (parâmetro MV_X_PNC21)
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 16/10/2026
@return logical, lAtiva
/*/
static function iaAtiva()

	local xMVIA := SuperGetMv( 'MV_X_PNC21',, .F. )

return ValType( xMVIA ) == 'L' .and. xMVIA

/*/{Protheus.doc} aiFilOk
Confirmação do filtro por IA: interpreta a descrição (U_JSAIFLT), apresenta ao usuário como a IA entendeu o
pedido (com opção de ver a expressão SQL) e, ao aplicar, atualiza os filtros do painel e a expressão cAIWhere
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 26/09/2026
@param oDlg, object, janela do filtro por IA (fechada quando o filtro é aplicado)
@return logical, lAplica
/*/
static function aiFilOk( oDlg )

	local oFiltro   as object
	local nOpc      := 0  as numeric
	local cMsg      := "" as character
	local cSQL      := "" as character
	local cTipos    := "" as character
	local lAplica   := .F. as logical

	if Empty( AllTrim( cAITexto ) )
		hlp( 'FILTRO_IA', 'Descreva o filtro desejado antes de confirmar.',;
			 'Exemplo: "chapas MDF 15mm da Fibraplac com estoque abaixo do mínimo".' )
	else
		oFiltro := U_JSAIFLT( cAITexto )
		if ValType( oFiltro ) == 'J'

			// Sem tipos na descrição: utiliza a pré-definição de tipos das configurações do painel
			cTipos := oFiltro['tipos']
			if Empty( cTipos )
				cTipos := AllTrim( aConfig[21] )
			endif

			cMsg := 'Entendi assim: '+ oFiltro['explicacao'] + CEOL + CEOL
			if ! Empty( oFiltro['fornome'] )
				cMsg += 'Fornecedor: '+ oFiltro['fornome'] + CEOL
			endif
			if Empty( cTipos )
				cMsg += 'Tipos de produto: todos'
			else
				cMsg += 'Tipos de produto: '+ cTipos
			endif

			if Empty( oFiltro['where'] )
				cSQL := 'Nenhuma condição adicional: o filtro utiliza apenas fornecedor e/ou tipos de produto.'
			else
				cSQL := 'WHERE '+ oFiltro['where']
			endif

			nOpc := 2
			while nOpc == 2
				nOpc := Aviso( 'Filtro por IA', cMsg, { 'Aplicar', 'Ver SQL', 'Ajustar' }, 3 )
				if nOpc == 2
					Aviso( 'Filtro por IA - expressão SQL', cSQL, { 'Voltar' }, 3 )
				endif
			enddo

			if nOpc == 1
				lAplica := .T.
				_aFilters[1] := Space( 200 )
				_aFilters[2] := PadR( cTipos, 200, ' ' )
				_aFilters[3] := PadR( oFiltro['fornecedor'], TAMSX3('A2_COD')[1], ' ' )
				_aFilters[4] := Space( TAMSX3(cFdGroup)[1] )
				_aFilters[5] := Space( TAMSX3('B1_COD')[1] )
				_aFilters[6] := PadR( oFiltro['loja'], TAMSX3('A2_LOJA')[1], ' ' )
				if SB1->( FieldPos( 'B1_XGPTP' ) ) > 0
					_aFilters[7] := Space( TAMSX3('B1_XGPTP')[1] )
				endif
				_aFilters[len(_aFilters)] := .F.
				cAIWhere := oFiltro['where']
				saveData( 'filters', _aFilters )
				saveData( 'filtro_ia' )
				oDlg:DeActivate()
			endif
			FreeObj( oFiltro )
		endif
	endif

return lAplica

/*/{Protheus.doc} valFilPro
Valida o conteúdo informado no filtro de pesquisa de produtos
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 11/25/2024
@param aFiltros, array, filtros escolhidos pelo usuário
@return logical, lValidated
/*/
static function valFilPro( aFiltros )
	local lValidated := .T. as logical
	lValidated := len( AllTrim( aFiltros[1] ) ) >= 3 .or. !Empty( aFiltros[3] ) .or. !Empty( aFiltros[4] ) .or. !Empty( aFiltros[5] )
	if ! lValidated
		lValidated := MsgYesNo( 'Você está pesquisando uma faixa de dados muito grande, está certo(a) de que deseja prosseguir?', 'A T E N Ç Ã O !' )
	endif
return lValidated

/*/{Protheus.doc} doFilter
Função para criação de filtro com a expressão digitada pelo usuário
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 19/06/2024
@param cText, character, texto informado pelo usuário na caixa de pesquisa
@param cField, character, nome do campo que vai ser usado para filtro
@return character, cFilter
/*/
static function doFilter( cText, cField )
	
	local cFilter := "" as character
	local aAux    := {} as array

	default cText := "" 
	default cField := ""

	if !Empty( cText ) .and. !Empty( cField )
		aAux := StrTokArr( AllTrim( Upper( cText ) ), ' ' )
		aEval( aAux, {|x| cFilter += iif( !Empty( cFilter ), ' .and. ', '' ) +"'"+ x +"' $ "+ cField } )
	else
		cFilter := ""
	endif

	// Se o filtro estiver preenchido, considera também registros já marcados
	// Facilitador para usuário poder filtrar vários fornecedores para analisar de uma única vez
	if !Empty( cFilter )
		cFilter := "("+ cFilter +") .or. !Empty(MARK)"
	endif

return cFilter

/*/{Protheus.doc} impPrdFor
Função para importar vínculo de produto versus fornecedor no Protheus
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 2/13/2025
@return logical, lSuccess
/*/
static function impPrdFor()
	
	local lSuccess := .T. as logical
	local cPath    := "" as character

	// Obtem arquivo com patch completo a partir do smartclient do usuário
	cPatch := AllTrim( cGetFile( 'Arquivo CSV |*.csv',; 
								 'Selecione o arquivo CSV que gostariade importar...',;
								 0 /* nMascPad */,;
								 "" /* cInitDir */,;
								 .T. /* lOpen */,;
								 GETF_LOCALHARD,;
								 .F. /* lServerTree */,;
								 .T. /* lKeepCase */ ) )
	
	// Se retornar vazio, é porque usuário cancelou o processo antes de selecionar a pasta
	if ! Empty( cPatch )
		if File( cPatch )
			MsAguarde( {|| lSuccess := procPrdFor( cPatch ) }, 'Aguarde!','Importando vínculo de produto e fornecedor...' )
			if lSuccess
				MsgInfo( 'Arquivo '+ cPath +' importado com sucesso!', 'S U C E S S O !' )
			endif
		else
			Hlp( 'ARQUIVO INVALIDO',;
				 'Caminho ou nome do arquivo é inválido!',;
				 'Selecione outro arquivo ou verifique se o caminho informado para o arquivo é válido.' )
		endif
	endif

return lSuccess

/*/{Protheus.doc} impData
Função de importação dos dados de produtos via excel
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 26/06/2024
@return character, cLastRun
/*/
static function impData( cLast )

	local lSuccess := .T. as logical
	local cPatch   := "" as character
	local cLastRun := "" as character
	
	// Obtem arquivo com patch completo a partir do smartclient do usuário
	cPatch := AllTrim( cGetFile( 'Arquivo CSV |*.csv',; 
								 'Selecione o arquivo CSV que gostariade importar...',;
								 0 /* nMascPad */,;
								 "" /* cInitDir */,;
								 .T. /* lOpen */,;
								 GETF_LOCALHARD,;
								 .F. /* lServerTree */,;
								 .T. /* lKeepCase */ ) )
	if ! Empty( cPatch )
		if File( cPatch )
			MsAguarde( {|| lSuccess := procData( cPatch ) }, 'Aguarde!','Importando índices de produtos...' )
			if lSuccess
				if GetMv( 'MV_X_PNC12', .T. /* lCheck */ )
					cLastRun := GetMv( 'MV_X_PNC12' )
				else
					cLastRun := cLast
				endif
				Processa( {|lEnd| fLoadInf(,,@lEnd) }, 'Aguarde!','Analisando dados do MRP...', .T. )
			endif
		else
			Hlp( 'ARQUIVO INVALIDO',;
				 'Caminho ou nome do arquivo é inválido!',;
				 'Selecione outro arquivo ou verifique se o caminho informado para o arquivo é válido.' )
		endif
	endif
return cLastRun

/*/{Protheus.doc} procPrdFor
Função de processamento do vínculo de produto e fornecedor
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 2/13/2025
@param cFile, character, patch completo do arquivo selecionado pelo usuário
@return logical, lSuccess
/*/
static function procPrdFor( cFile )

	local lSuccess := .T. as logical
	local oFile    := FWFileReader():New( cFile )
	local cLine    := "" as character
	local aAux     := {} as array
	local lExist   := .F. as logical
	local nField   := 0 as numeric
	local nSize    := 0 as numeric
	local nRead    := 0 as numeric
	local nPerc    := 0 as numeric
	local cMessage := "" as character
	local nFail    := 0 as numeric
	local nLine    := 0 as numeric
	local cChave   := "" as character
	
	Private aFileHdr := {} as array

	// Verifica se tem permissão de leitura para abrir o arquivo
	if oFile:Open()
		
		nSize := oFile:GetFileSize()

		// Seta o índice de pesquisa
		DBSelectArea( "SA5" )
		SA5->( DBSetOrder( 1 ) )		// PRODUTO + DATA

		// Enquanto encontrar linhas no arquivo, processa as informações...
		while oFile:hasLine() .and. lSuccess
			// Obtem as linhas do arquivo
			cLine := AllTrim(oFile:GetLine())
			nLine++
			aAux  := StrTokArr2( cLine, ';' )

			nRead := oFile:getBytesRead()
			nPerc := Round( (nRead/nSize)*100,0)
			if nPerc < 10
				cMessage := "Bora trabalhar! Iniciando os trabalhos, "+ cValToChar( nPerc ) +'% já foi!'
			elseif nPerc < 50
				cMessage := "Tenha paciência, logo chegaremos na metade! Já estamos em "+ cValToChar( nPerc ) +'%...'
			elseif nPerc < 80
				cMessage := "Não disse? Falta só "+ cValToChar( 100-nPerc ) +'% para finalizar...'
			else
				cMessage := "Agora é mamão com açúcar, faltando "+ cValToChar( 100-nPerc ) +'% nem dá mais tempo de tomar café...'
			endif
			MsProcTxt( cMessage )
			
			// Quando estiver na primeira linha, popula o vetor do cabeçalho para saber quais campos existem no arquivo
			if len( aFileHdr ) == 0
				aEval( aAux, {|x| aAdd( aFileHdr, { x,;
													GetSX3Cache( x, 'X3_TIPO' ),;
													GetSX3Cache( x, 'X3_TAMANHO' ),;
													GetSX3Cache( x, 'X3_DECIMAL' ),;
													GetSX3Cache( x, 'X3_DECIMAL' ) } ) } )
			else
				// Verifica se o ID do produto está presente no registro do arquivo
				// Verifica também se o produto da linha do arquivo é um registro apto para uso 
				if checkStruct( "SA5", aFileHdr ) 
					
					DBSelectArea( 'SA5' )
					SA5->( DBSetOrder( 1 ) )		// A5_FORNECE + A5_LOJA + A5_PRODUTO
					if SB1->( DBSeek( FWxFilial( 'SB1' ) + aAux[gt( "A5_PRODUTO" )] ) )

						DBSelectArea( 'SA2' )
						SA2->( DBSetOrder( 1 ) )		// A2_COD + A2_LOJA
						if SA2->( DBSeek( FWxFilial( 'SA2' ) + PADR( AllTrim( aAux[gt( 'A5_FORNECE' )]),TAMSX3('A2_COD')[1], ' ' ) +; 
						 PADR( AllTrim( aAux[gt( 'A5_LOJA' )]),TAMSX3('A2_LOJA')[1], ' ' ) ) )
							// Tenta localizar registro do produto na data informada para garantir que o registro não vai se repetir
							lExist := SA5->( DBSeek( FWxFilial( "SA5" ) + PADR(AllTrim( aAux[gt( 'A5_FORNECE' )] ), TAMSX3('A5_FORNECE')[1], ' ' ) + aAux[gt( 'A5_LOJA' )] + aAux[gt( 'A5_PRODUTO' )] ) )
							if ! lExist
								// Se o código da chave estiver informada no arquivo, utiliza a do arquivo, do contrário, gera uma nova com base na sequencia das chaves existentes na tabela
								if gt( 'A5_CHAVE' ) == 0
									cChave := newKey()
								else
									cChave := aAux[gt( 'A5_CHAVE' )]
								endif

								// Se o registro já existe para of produto, atualiza os dados
								RecLock( "SA5", !lExist )
									
									SA5->( FieldPut( FieldPos( 'A5_FILIAL' ), FWxFilial( "SA5" ) ) )
									
									if !lExist
										SA5->( FieldPut( FieldPos( 'A5_CHAVE' ), cChave ) )
									endif

									for nField := 1 to len( aFileHdr )
										if SA5->( FieldPos( aFileHdr[nField][1] ) ) > 0
											SA5->( FieldPut( FieldPos( aFileHdr[nField][1] ), typeAdapt( aFileHdr[nField][1], aAux[gt( aFileHdr[nField][1] )] ) ) )
										endif
									next nField

									// Quando nome do fornecedor não for informado no arquivo, preenche automaticamente conforme cadastro
									if aScan( aFileHdr, {|x| AllTrim(x) == 'A5_NOMEFOR' } ) == 0
										SA5->A5_NOMEFOR := SA2->A2_NOME
									endif

									// Quando o nome do produto não for informado no arquivo, preenche automaticamente conforme cadastro
									if aScan( aFileHdr, {|x| AllTrim(x) == 'A5_NOMPROD' } ) == 0
										SA5->A5_NOMPROD := SB1->B1_DESC
									endif
									
								SA5->( MsUnlock() )
								
							endif
							
						else
							nFail++
							ConOut( 'O fornecedor '+ aAux[gt( 'A5_FORNECE' )] +' da linha '+ StrZero( nLine, 5 ) +' nao foi localizado' )	
						endif
					else
						nFail++
						ConOut( 'O produto '+ aAux[gt( 'A5_PRODUTO' )] +' da linha '+ StrZero( nLine, 5 ) +' nao foi localizado' )
					endif
				else
					lSuccess := .F.
				endif
			endif
			
		end
		oFile:Close()
		
		if nFail > 0
			Hlp( 'INCONSISTENCIAS',;
				cValToChar(nFail) +' registros da planilha apresentaram problemas no momento da checagem de seus respectivos cadastros (produto e/ou fornecedor) e, sendo assim, não chegaram a ser importados',;
				'Verifique o arquivo console.log do servidor para identificar os códigos que foram ignorados na importação' )
		endif

	endif
return lSuccess

/*/{Protheus.doc} newKey
Obtem nova chave do campo A5_CHAVE na função de importação do vínculo de produto versus fornecedor
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 2/13/2025
@return character, cNewKey
/*/
static function newKey()`

	local cNewKey := StrZero(1,TAMSX3( 'A5_CHAVE' )[1] )
	local cQuery := "" as character
	local cAlias := "" as character

	// MOnta query para leitura do ultimo número utilizado
	cQuery := "SELECT COALESCE(MAX(A5_CHAVE),'"+ cNewKey +"') A5_CHAVE FROM "+ RetSqlName( 'SA5' ) +" WHERE A5_FILIAL = '"+ FWxFilial( 'SA5' ) +"' AND D_E_L_E_T_ = ' ' "
	cAlias := MpSysOpenQuery( cQuery )
	if !Empty( ( cAlias )->A5_CHAVE )
		cNewKey := Soma1( ( cAlias )->A5_CHAVE )
	endif
	( cAlias )->( DBCloseArea() )
	
return cNewKey

/*/{Protheus.doc} checkStruct
Função para checar se os campos obrigatórios estão vindo no arquivo .csv
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 2/13/2025
@param cAlias, character, Alias que está sendo validado
@param aHeader, array, Cabeçalho contendo o nome físico dos campos que estão sendo informados no arquivo para importação
@return logical, lSuccess
/*/
static function checkStruct( cAlias, aHeader )
	local lSuccess := .T. as logical
	local aFldSA5  := { "A5_FORNECE", "A5_LOJA", "A5_PRODUTO" }
	local nField   := 0 as numeric
	if cAlias == 'SA5'		// Produto versus fornecedor
		for nField := 1 to len( aFldSA5 )
			lSuccess := lSuccess .and. aScan( aHeader, {|x| AllTrim(x[1]) == AllTrim(aFldSA5[nField]) } ) > 0
		next nField
		if ! lSuccess
			Hlp( 'ESTRUTURA INVALIDA',;
				'Os campos obrigatórios para importação do vínculo entre produto e fornecedor não foram encontrados no arquivo .csv',;
				'Verifique se os campos obrigatórios estão presentes no arquivo e tente novamente' )
		endif
	endif
return lSuccess

/*/{Protheus.doc} procData
Função para processamento do arquivo .csv
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 26/06/2024
@param cFile, character, patch completo do arquivo a ser importado
@return logical, lSuccess
/*/
static function procData( cFile )
	
	local lSuccess := .T. as logical
	local oFile    := FWFileReader():New( cFile )
	local cLine    := "" as character
	local aAux     := {} as array
	local lExist   := .F. as logical
	local nField   := 0 as numeric
	local nSize    := 0 as numeric
	local nRead    := 0 as numeric
	local nPerc    := 0 as numeric
	local cMessage := "" as character
	local lMVPNC12 := GetMv( 'MV_X_PNC12', .T. /* lCheck */ )
	local cDtTime  := "" as character
	local nFail    := 0 as numeric
	local nLine    := 0 as numeric
	
	Private aFileHdr := {} as array

	// Verifica se tem permissão de leitura para abrir o arquivo
	if oFile:Open()
		
		nSize := oFile:GetFileSize()
		// Seta o índice de pesquisa
		openZB3()
		DBSelectArea( cZB3 )
		( cZB3 )->( DBSetOrder( 1 ) )		// FILIAL+PROD+DTREF

		// Enquanto encontrar linhas no arquivo, processa as informações...
		while oFile:hasLine() .and. lSuccess
			// Obtem as linhas do arquivo
			cLine := AllTrim(oFile:GetLine())
			nLine++
			aAux  := StrTokArr2( cLine, ';' )

			nRead := oFile:getBytesRead()
			nPerc := Round( (nRead/nSize)*100,0)
			if nPerc < 10
				cMessage := "Bora trabalhar! Iniciando os trabalhos, "+ cValToChar( nPerc ) +'% já foi!'
			elseif nPerc < 50
				cMessage := "Tenha paciência, logo chegaremos na metade! Já estamos em "+ cValToChar( nPerc ) +'%...'
			elseif nPerc < 80
				cMessage := "Não disse? Falta só "+ cValToChar( 100-nPerc ) +'% para finalizar...'
			else
				cMessage := "Agora é mamão com açúcar, faltando "+ cValToChar( 100-nPerc ) +'% nem dá mais tempo de tomar café...'
			endif
			MsProcTxt( cMessage )
			
			// Quando estiver na primeira linha, popula o vetor do cabeçalho para saber quais campos existem no arquivo
			if len( aFileHdr ) == 0
				aEval( aAux, {|x| aAdd( aFileHdr, { x,;
													GetSX3Cache( x, 'X3_TIPO' ),;
													GetSX3Cache( x, 'X3_TAMANHO' ),;
													GetSX3Cache( x, 'X3_DECIMAL' ),;
													GetSX3Cache( x, 'X3_DECIMAL' ) } ) } )
			else
				// Verifica se o ID do produto está presente no registro do arquivo
				// Verifica também se o produto da linha do arquivo é um registro apto para uso 
				if gt( 'PROD' ) > 0 .and. gt( 'DTREF' ) > 0 
					
					DBSelectArea( 'SB1' )
					SB1->( DBSetOrder( 1 ) )
					if SB1->( DBSeek( FWxFilial( 'SB1' ) + aAux[gt( 'PROD' )] ) )
						// Tenta localizar registro do produto na data informada para garantir que o registro não vai se repetir
						lExist := ( cZB3 )->( DBSeek( cFilAnt + aAux[gt( 'PROD' )] + DtoS(CtoD(aAux[gt( 'DTREF' )])) ) )

						// Se o registro já existe para o produto, atualiza os dados
						RecLock( cZB3, !lExist )
							( cZB3 )->( FieldPut( FieldPos( 'FILIAL' ), cFilAnt ) )
							for nField := 1 to len( aFileHdr )
								if ( cZB3 )->( FieldPos( aFileHdr[nField][1] ) ) > 0
									( cZB3 )->( FieldPut( FieldPos( aFileHdr[nField][1] ), typeAdapt( aFileHdr[nField][1], aAux[gt( aFileHdr[nField][1] )] ) ) )
								endif
							next nField
						( cZB3 )->( MsUnlock() )
					else
						nFail++
						ConOut( 'O produto '+ aAux[gt( 'PROD' )] +' da linha '+ StrZero( nLine, 5 ) +' nao foi localizado' )
					endif
					
				elseif ! gt( 'PROD' ) > 0 .or. ! gt( 'DTREF' ) > 0 
					Hlp( 'CAMPOS CHAVE',;
						'Os campos de codigo do produto e/ou data não foram informados no arquivo .csv',;
						'Esses campos são obrigatórios para o registro dos índices de produtos' )
					lSuccess := .F.
				endif
			endif
			
		end
		oFile:Close()
		
		// Grava data de importação do índice
		if lMVPNC12
			cDtTime := FWTimeStamp(2)
			PutMV( 'MV_X_PNC12', cDtTime )
		endif

		if nFail > 0
			Hlp( 'PRODUTOS INEXISTENTES',;
				cValToChar(nFail) +' produtos da planilha não foram localizados no cadastro e, sendo assim, não chegaram a ser importados',;
				'Verifique o arquivo console.log do servidor para identificar os códigos que foram ignorados na importação' )
		endif

	endif
return lSuccess

/*/{Protheus.doc} typeAdapt
Função para conversão da informação lida a partir do arquivo texto para a tipagem do campo definida na estrutura da tabela de índices por produto
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 26/06/2024
@param cField, character, ID do campo
@param cInfo, character, texto lido do arquivo
@return variadic, xRet
/*/
static function typeAdapt( cField, cInfo )
	local xRet := Nil
	local aStr  := U_JSGETSTR( cZB3 )
	local nPos  := aScan( aStr, {|x| AllTrim( x[1] ) == AllTrim( cField ) } )
	local cType := iif( nPos > 0, aStr[nPos][2], 'C' )
	local nDec  := iif( nPos > 0, aStr[nPos][4], 0 )
	if cType == 'N'			// Numérico
		xRet := Round( Val( StrTran( AllTrim( cInfo ), ',', '.' ) ), nDec )
	elseif cType == 'D'		// Data
		xRet := CtoD( cInfo )
	elseif cType == 'L'		// Lógico
		xRet := AllTrim(StrTran( cInfo, '.', '' )) == 'T'
	else					// Texto
		xRet := cInfo
	endif
return xRet


/*/{Protheus.doc} gt
Função para retornar posição de um campo no header do arquivo
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 26/06/2024
@param cField, character, id do campo
@return numeric, nPos
/*/
static function gt( cField )
return aScan( aFileHdr, {|x| AllTrim( x[1] ) == AllTrim( cField ) } )

/*/{Protheus.doc} someChange																												
Função chamada quando o sistema perceber qualquer alteração em um dos campos da tela
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 14/08/2024
/*/
static function someChange( lReset )
	
	local cVar      := upper(ReadVar())
	local aLast     := {}  as array
	local lST       := .F. as logical
	local n         := 1   as numeric
	local nFatorIPI := 0   as numeric
	
	default lReset  := .F.

	// Quando filial diferente, para executar os cálculos, muda a filial e reposiciona o SM0
	if ! cFilAnt == SD1TMP->D1_FILIAL
		cFilAnt := SD1TMP->D1_FILIAL
		FWSM0Util():setSM0PositionBycFilAnt()
	endif

	DBSelectArea( 'SA2' )
	SA2->( DBSetOrder( 1 ) )
	SA2->( DBSeek( FWxFilial('SA2' ) + SD1TMP->D1_FORNECE + SD1TMP->D1_LOJA ) )

	// Se já existir cálculo em memória, encerra e começa outro
	if MaFisFound("NF")
		MaFisEnd()
	endif

	DBSelectArea( 'SB1' )
	SB1->( DBSetOrder( 1 ) )
	SB1->( DBSeek( FWxFilial( 'SB1' ) + SD1TMP->D1_COD ) )
	
	// Inicializa cálculo de impostos da NF
	MAFisIni( SD1TMP->D1_FORNECE,;
			SD1TMP->D1_LOJA,;
			'F',;
			SD1TMP->D1_TIPO,;
			Nil,;
			MaFisRelImp("MT100", {"SF1", "SD1"}),;
			Nil,;
			.T.,;
			"SB1",;
			"MATA103" )

	// Entrada
	if lReset

		DBSelectArea( 'SF4' )
		SF4->( DBSetOrder( 1 ) )
		SF4->( DBSeek( FWxFilial( 'SF4' ) + SD1TMP->D1_TES ) )
		
		cGetTES := SD1TMP->D1_TES
		cGetDTE := RetField("SF4", 1, FWxFilial( 'SF4' ) + cGetTES, 'F4_TEXTO' )
		nGetUOC := SD1TMP->D1_VUNIT
		nValFin := Round(SD1TMP->VALFIN / SD1TMP->D1_QUANT, 2)
		nGetFin := Round( nValFin / SD1TMP->D1_VUNIT * 100,2)
		nOutFre := SD1TMP->VALFRT / SD1TMP->D1_QUANT
		nGetLuc := getLucro( SD1TMP->D1_COD, SuperGetMV( 'MV_X_PNC05',,0 ) )
		
		cGetCod := SD1TMP->D1_COD
		cGetDes := RetField( 'SB1', 1, FWxFilial( 'SB1' ) + SD1TMP->D1_COD, 'B1_DESC' )
		cGetUM  := RetField( 'SB1', 1, FWxFilial( 'SB1' ) + SD1TMP->D1_COD, 'B1_UM' )
		cGetNCM := RetField( 'SB1', 1, FWxFilial( 'SB1' ) + SD1TMP->D1_COD, 'B1_POSIPI' )
		nGetIPS := RetField( 'SB1', 1, FWxFilial( 'SB1' ) + SD1TMP->D1_COD, 'B1_IPI' )

		// PE para substituir produto que vai receber o preço calculado pela rotina de formação de preços
		// Utilizado para os casos em que o preço de venda é calculado sobre o custo da matéria-prima, mas o produto que é vendido é o PA
		if ExistBlock( 'PEPNC06' )
			cPrdAlt := ExecBlock( 'PEPNC06', .F., .F., SD1TMP->D1_COD )
			if ! ValType( cPrdAlt ) == 'C' .or. Empty( cPrdAlt ) .or. !ExistCpo( "SB1", cPrdAlt, 1)
				cPrdAlt := SD1TMP->D1_COD
			endif
		else
			cPrdAlt := SD1TMP->D1_COD
		endif
		oPanFld2:cCaption := "Formação de Preços "+ AllTrim(cPrdAlt) +"-"+ AllTrim( RetField( 'SB1', 1, FWxFilial( 'SB1' ) + cPrdAlt, 'B1_DESC' ) ) +'  '

	else
		if cVar == 'NGETUOC'
			// MaFisAlt( "IT_PRCUNI", nGetUOC, n )
			// MaFisTes( cGetTES, SF4->(Recno()), n )
		elseif cVar == 'CGETTES'
			// MaFisAlt( "IT_TES", cGetTES, n )
			// MaFisTes( cGetTES, SF4->(Recno()), n )
			cGetDTE := RetField("SF4", 1, FWxFilial( 'SF4' ) + cGetTES, 'F4_TEXTO' )
		elseif cVar == 'NGETICM'  
			// MaFisAlt( "IT_ALIQICM", nGetICM, n )
			// MaItArred( n, { "IT_BASEICM", "IT_VALICM" } )
		elseif cVar == 'NGETIPI'
			// MaFisAlt( "IT_ALIQIPI", nGetIPI, n )
		elseif cVar == 'NGETFRE'
			// MaFisAlt( "IT_VLR_FRT", Round((nGetFre/100)*nGetUOC, 2), n )
			nOutFre := Round((nGetFre/100)*nGetUOC, 2)
		elseif cVar == 'NVALFRE'
			nOutFre := nValFre
			// MaFisAlt( "IT_VLR_FRT", nValFre, n )
		elseif cVar == 'NGETICF'
			// MaFisAlt( "IT_ICMFRETE", nGetICF, n )
		elseif cVar == 'NGETST'
			// MaFisAlt( "IT_ALIQSOL", nGetST, n )
		elseif cVar == 'NVALFIN'
			nGetFin := Round( nValFin / nGetUOC * 100,2)
		elseif cVar == 'NGETFIN'
			nValFin := Round((nGetFin/100) * nGetUOC,2)
		endif
	endif

	MAFisAdd(;
			SD1TMP->D1_COD,;    	// 01 - Codigo do Produto                    ( Obrigatorio )
			SD1TMP->D1_TES,;        // 02 - Codigo do TES                        ( Opcional )
			SD1TMP->D1_QUANT,;  	// 03 - Quantidade                           ( Obrigatorio )
			nGetUOC,;      			// 04 - Preco Unitario                       ( Obrigatorio )
			SD1TMP->D1_VALDESC,;    // 05 - Desconto
			Nil,;      				// 06 - Numero da NF Original                ( Devolucao/Benef )
			Nil,;    				// 07 - Serie da NF Original                 ( Devolucao/Benef )
			0,;                  	// 08 - RecNo da NF Original no arq SD1/SD2
			SD1TMP->D1_VALFRE,;     // 09 - Valor do Frete do Item               ( Opcional )
			SD1TMP->D1_DESPESA,;    // 10 - Valor da Despesa do item             ( Opcional )
			SD1TMP->D1_SEGURO,;     // 11 - Valor do Seguro do item              ( Opcional )
			0,;                  	// 12 - Valor do Frete Autonomo              ( Opcional )
			nGetUOC * SD1TMP->D1_QUANT,;      // 13 - Valor da Mercadoria                  ( Obrigatorio )
			0,;                  	// 14 - Valor da Embalagem                   ( Opcional )
			SB1->( RecNo() ),;     	// 15 - RecNo do SB1
			SF4->( RecNo() );       // 16 - RecNo do SF4
			)

	nGetUOC := MaFisRet( n, 'IT_PRCUNI' )
	nGetICM := MaFisRet( n, 'IT_ALIQICM' )
	cRICM   := SF4->F4_CREDICM
	nValICM := Round(MaFisRet( n, 'IT_VALICM' )/MaFisRet( n, 'IT_QUANT' ),2) * iif( cRICM == 'S', -1, 1)
	nGetIPI := MaFisRet( n, 'IT_ALIQIPI' )
	
	// Calcula o fator do IPI para composição do custo
	if SF4->F4_CREDIPI == 'S' .and. SF4->F4_IPI == 'S'
		nFatorIPI := 1
	elseif SF4->F4_CREDIPI == 'N'
		nFatorIPI := 1
	elseif SF4->F4_CREDIPI == 'S' .and. SF4->F4_IPI == 'R'
		nFatorIPI := -1
	endif

	nValIPI := Round( ( MaFisRet( n, 'IT_VALIPI' )/MaFisRet( n, 'IT_QUANT' ) ) * nFatorIPI,2) 	
	nValFre := Round(MaFisRet( n, 'IT_VLR_FRT' )/MaFisRet( n, 'IT_QUANT' ),2) + nOutFre
	nGetFre := Round((nValFre / nGetUOC) * 100, 2)
	nGetICF := MaFisRet( n, 'IT_ICMFRETE' )
	nValICF := Round(((MaFisRet( n, 'IT_ICMFRETE' )/100) * MaFisRet( n, 'IT_VLR_FRT' ))/MaFisRet( n, 'IT_QUANT' ),2) * -1
	nGetOut := Round((MaFisRet( n, 'IT_DESPESA' )/(MaFisRet( n, 'IT_TOTAL' )- MaFisRet( n, 'IT_DESCONTO' ))) * 100,2)
	nValOut := Round(MaFisRet( n, 'IT_DESPESA' )/MaFisRet( n, 'IT_QUANT' ),2)

	// Só atribui alíquota no campo, quando valor for diferente de 0
	if MaFisRet( n, "IT_VALPS2" ) != 0 .or. MaFisRet( n, 'IT_VALCF2' ) != 0
		nGetPC  := MaFisRet( n, 'IT_ALIQPIS' ) + MaFisRet( n, 'IT_ALIQCOF' )
	else
		nGetPC  := 0
	endif
	nValPC  := ((MaFisRet( n, "IT_VALPS2" ) + MaFisRet( n, 'IT_VALCF2' )) / MaFisRet( n, 'IT_QUANT' ) ) * -1
	
	// Só exibe alíquota do ICMS ST quando o valor calculado for maior que 0
	if MaFisRet( n, 'IT_VALSOL' ) > 0
		nGetST  := MaFisRet( n, 'IT_ALIQSOL' )
	else
		nGetST  := 0
	endif

	// Valor ST por unidade do produto
	nValST  := Round(MaFisRet( n, 'IT_VALSOL' ) / MaFisRet( n, 'IT_QUANT' ),2)
	
	// Verifica se teve ST na entrada, se teve, preenche MVA
	lST := MaFisRet( n, 'IT_VALSOL' ) > 0
	if lST
		nGetMVA := MaFisRet( n, 'IT_MARGEM' )
	else
		nGetMVA := 0
	endif

	nGetCuL := nGetUOC +; 
			   iif( cRICM == 'S', nValICM, iif( cRICM == 'N' .and. SF4->F4_AGREG = 'I', nValICM, 0 ) ) +; 
			   nValPC +; 
			   iif( SF4->F4_CREDIPI == 'S' .and. SF4->F4_IPI == 'S', 0, nValIPI ) +;
			   nValFre + nValICF + nValOut + nValFin + nValST
	nGetCuM := RetField( 'SB2', 1, SD1TMP->D1_FILIAL + SD1TMP->D1_COD + SD1TMP->D1_LOCAL, 'B2_CM1' )

	// Saída
	nGetTCV := nGetLuc + nGetPCV +; 
			   iif( SB1->B1_PICMRET > 0 .and. lST, 0, nGetICV ) +; 
				   nGetOpe + nGetCSL + nGetIRP + nGetIna

	nGetPSL := nGetCuL / ( 1-(nGetTCV-nGetLuc)/100)
	nGetSug := Round(iif( cVar == 'NGETSUG', nGetSug, ( nGetCuL / ( 1-(nGetTCV/100) ) ) / ( 1-(nGetFiV/100) ) ),TAMSX3('DA1_PRCVEN')[2])
	nGetScI := nGetSug + ( nGetSug * ( nGetIPS/100 ) )
	nGetMg1 := ( (nGetSug-nGetCuL) / nGetSug ) * 100
	nGetPrc := RetField( 'DA1', 1, FWxFilial( 'DA1' ) + cGetTab + cPrdAlt, "DA1_PRCVEN" )
	nGetMg2 := iif( nGetPrc > 0, ( (nGetPrc-nGetCuL) / nGetPrc ) * 100, 0 )
	nGetPCI := nGetPrc + ( nGetPrc * (nGetIPS/100) )

	// Obtem os dados da ultima nota	
	aLast   := getLastDoc( SD1TMP->D1_COD )
	if Len( aLast ) > 0
		nGetUPr := aLast[1]
		nGetUQt := aLast[2]
		dGetUDt := aLast[3]
		cGetUPz := aLast[4]
		cGetNF  := aLast[5]
		cGetUFi := aLast[6]
		cGetUFo := aLast[7]
	endif
	oDlgDoc:Refresh()

	// Se já existir cálculo em memória, encerra e começa outro
	if MaFisFound("NF")
		MaFisEnd()
	endif

return nil

/*/{Protheus.doc} ultEntPrd
Preenche, nas linhas por filial da grid, a data e a quantidade da última entrada de compra de cada produto: data
de digitação (F1_DTDIGIT) da nota mais recente do tipo Normal, já classificada e com TES que gera duplicata - mesmo
critério da "Última Entrada" da tela de entradas (getLastDoc) - e a soma das quantidades (D1_QUANT) do produto nas
notas com esse mesmo critério digitadas nessa data. Notas de fornecedores que são empresas do grupo econômico só
entram quando a filial considera transferências entre empresas do grupo (configuração Transferência de Filial).
Por desempenho, é uma consulta separada da query principal (que também é usada pelo recálculo de índices),
agrupada por produto, feita por filial em lotes de códigos e apenas para os produtos carregados
@type function
@version 25.0003
@author Jean Carlos Pandolfo Saggin
@since 22/10/2026
@param aLinhas, array, linhas por filial (_aProdFil, com a filial na última posição), alteradas por referência
/*/
static function ultEntPrd( aLinhas )

	local aFils    := {} as array					// { filial, { códigos distintos } }
	local oVistos  := JsonObject():New() as object
	local oDatas   := JsonObject():New() as object	// filial|código -> { data (AAAAMMDD), quantidade }
	local cFilBkp  := cFilAnt as character
	local cQuery   := "" as character
	local cAlias   := "" as character
	local cCodigos := "" as character
	local cGrupo   := "" as character
	local cChave   := "" as character
	local cFilLin  := "" as character
	local cTesVaz  := Space( TAMSX3( 'D1_TES' )[1] ) as character
	local aGrupo   := {} as array
	local aInfo    := {} as array
	local lExclui  := .F. as logical
	local nFil     := 0  as numeric
	local nX       := 0  as numeric
	local nIni     := 0  as numeric
	local nPos     := 0  as numeric
	local xData

	if ( nPosUEn <= 2 .and. nPosQUE <= 2 ) .or. len( aLinhas ) == 0
		return Nil
	endif

	// Códigos distintos por filial (filial na última posição de cada linha)
	for nX := 1 to len( aLinhas )
		cFilLin := aLinhas[nX][len( aLinhas[nX] )]
		cChave  := cFilLin +'|'+ AllTrim( aLinhas[nX][nPosPrd] )
		if ! oVistos:hasProperty( cChave )
			oVistos[cChave] := .T.
			nPos := aScan( aFils, {|x| x[1] == cFilLin } )
			if nPos == 0
				aAdd( aFils, { cFilLin, {} } )
				nPos := len( aFils )
			endif
			aAdd( aFils[nPos][2], aLinhas[nX][nPosPrd] )
		endif
	next nX

	// Fornecedores que são empresas do grupo econômico (lidos uma única vez)
	aGrupo := U_JSSUPSM0()
	for nX := 1 to len( aGrupo )
		if ! Empty( cGrupo )
			cGrupo += ","
		endif
		cGrupo += "'"+ aGrupo[nX] +"'"
	next nX

	for nFil := 1 to len( aFils )
		cFilAnt := aFils[nFil][1]
		lExclui := ! Empty( cGrupo ) .and. ! U_JSTRFFIL( cFilAnt )
		for nIni := 1 to len( aFils[nFil][2] ) step ULT_LOTE
			cCodigos := ""
			for nX := nIni to Min( nIni + ULT_LOTE - 1, len( aFils[nFil][2] ) )
				if ! Empty( cCodigos )
					cCodigos += ","
				endif
				cCodigos += "'"+ StrTran( aFils[nFil][2][nX], "'", "''" ) +"'"
			next nX

			// U: data da última entrada de compra de cada produto do lote
			cQuery := "SELECT U.D1_COD, U.ULTENT, SUM( UD1.D1_QUANT ) QTDULT " + CEOL
			cQuery += "FROM ( " + CEOL
			cQuery += "SELECT D1.D1_COD, MAX( F1.F1_DTDIGIT ) ULTENT " + CEOL
			cQuery += "FROM "+ RetSqlName( 'SD1' ) +" D1 " + CEOL
			cQuery += "INNER JOIN "+ RetSqlName( 'SF1' ) +" F1 " + CEOL
			cQuery += " ON F1.F1_FILIAL  = D1.D1_FILIAL "+ CEOL
			cQuery += "AND F1.F1_DOC     = D1.D1_DOC "+ CEOL
			cQuery += "AND F1.F1_SERIE   = D1.D1_SERIE "+ CEOL
			cQuery += "AND F1.F1_FORNECE = D1.D1_FORNECE "+ CEOL
			cQuery += "AND F1.F1_LOJA    = D1.D1_LOJA "+ CEOL
			cQuery += "AND F1.F1_TIPO    = D1.D1_TIPO "+ CEOL
			cQuery += "AND F1.D_E_L_E_T_ = ' ' "+ CEOL
			cQuery += "INNER JOIN "+ RetSqlName( 'SF4' ) +" F4 " + CEOL
			cQuery += " ON F4.F4_FILIAL  = '"+ FWxFilial( 'SF4' ) +"' "+ CEOL
			cQuery += "AND F4.F4_CODIGO  = D1.D1_TES "+ CEOL
			cQuery += "AND F4.F4_DUPLIC  = 'S' "+ CEOL									// Apenas compras (TES que gera duplicata)
			cQuery += "AND F4.D_E_L_E_T_ = ' ' "+ CEOL
			cQuery += "WHERE D1.D1_FILIAL  = '"+ FWxFilial( 'SD1' ) +"' "+ CEOL
			cQuery += "  AND D1.D1_COD     IN ( "+ cCodigos +" ) "+ CEOL
			cQuery += "  AND D1.D1_TIPO    = 'N' "+ CEOL									// Apenas notas do tipo Normal
			cQuery += "  AND D1.D1_TES     <> '"+ cTesVaz +"' "+ CEOL						// Apenas notas já classificadas
			if lExclui
				cQuery += "  AND D1.D1_FORNECE NOT IN ( "+ cGrupo +" ) "+ CEOL		// Desconsidera empresas do grupo econômico
			endif
			cQuery += "  AND D1.D_E_L_E_T_ = ' ' "+ CEOL
			cQuery += "GROUP BY D1.D1_COD ) U " + CEOL
			// UD1/UF1/UF4: itens do produto nas notas de compra digitadas na data da última entrada (mesmos critérios)
			cQuery += "INNER JOIN "+ RetSqlName( 'SD1' ) +" UD1 " + CEOL
			cQuery += " ON UD1.D1_FILIAL  = '"+ FWxFilial( 'SD1' ) +"' "+ CEOL
			cQuery += "AND UD1.D1_COD     = U.D1_COD "+ CEOL
			cQuery += "AND UD1.D1_TIPO    = 'N' "+ CEOL
			cQuery += "AND UD1.D1_TES     <> '"+ cTesVaz +"' "+ CEOL
			if lExclui
				cQuery += "AND UD1.D1_FORNECE NOT IN ( "+ cGrupo +" ) "+ CEOL
			endif
			cQuery += "AND UD1.D_E_L_E_T_ = ' ' "+ CEOL
			cQuery += "INNER JOIN "+ RetSqlName( 'SF1' ) +" UF1 " + CEOL
			cQuery += " ON UF1.F1_FILIAL  = UD1.D1_FILIAL "+ CEOL
			cQuery += "AND UF1.F1_DOC     = UD1.D1_DOC "+ CEOL
			cQuery += "AND UF1.F1_SERIE   = UD1.D1_SERIE "+ CEOL
			cQuery += "AND UF1.F1_FORNECE = UD1.D1_FORNECE "+ CEOL
			cQuery += "AND UF1.F1_LOJA    = UD1.D1_LOJA "+ CEOL
			cQuery += "AND UF1.F1_TIPO    = UD1.D1_TIPO "+ CEOL
			cQuery += "AND UF1.F1_DTDIGIT = U.ULTENT "+ CEOL
			cQuery += "AND UF1.D_E_L_E_T_ = ' ' "+ CEOL
			cQuery += "INNER JOIN "+ RetSqlName( 'SF4' ) +" UF4 " + CEOL
			cQuery += " ON UF4.F4_FILIAL  = '"+ FWxFilial( 'SF4' ) +"' "+ CEOL
			cQuery += "AND UF4.F4_CODIGO  = UD1.D1_TES "+ CEOL
			cQuery += "AND UF4.F4_DUPLIC  = 'S' "+ CEOL
			cQuery += "AND UF4.D_E_L_E_T_ = ' ' "+ CEOL
			cQuery += "GROUP BY U.D1_COD, U.ULTENT "

			cAlias := MPSysOpenQuery( cQuery )
			while ! ( cAlias )->( EOF() )
				oDatas[ cFilAnt +'|'+ AllTrim( ( cAlias )->D1_COD ) ] := { ( cAlias )->ULTENT, ( cAlias )->QTDULT }
				( cAlias )->( DBSkip() )
			end
			( cAlias )->( DBCloseArea() )
		next nIni
	next nFil
	cFilAnt := cFilBkp

	for nX := 1 to len( aLinhas )
		cChave := aLinhas[nX][len( aLinhas[nX] )] +'|'+ AllTrim( aLinhas[nX][nPosPrd] )
		if oDatas:hasProperty( cChave )
			aInfo := oDatas[cChave]
			xData := aInfo[1]
			if ValType( xData ) == 'C'
				xData := StoD( xData )
			endif
			if nPosUEn > 2 .and. ValType( xData ) == 'D'
				aLinhas[nX][nPosUEn] := xData
			endif
			if nPosQUE > 2 .and. ValType( aInfo[2] ) == 'N'
				aLinhas[nX][nPosQUE] := aInfo[2]
			endif
		endif
	next nX

	FreeObj( oVistos )
	FreeObj( oDatas )

return Nil

/*/{Protheus.doc} getLastDoc
Função para identificar a ultima nota de entrada do cliente
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 04/09/2024
@param cProduto, character, ID do produto
@return array, aLast
/*/
static function getLastDoc( cProduto )

	local aData  := {} as array
	local cQuery := "" as character

	// Query para identificar a ultima nota
	cQuery := "SELECT COALESCE(MAX(D1.R_E_C_N_O_),0) RECSD1 "
	cQuery += "FROM "+ RetSqlName( 'SD1' ) +" D1 "
	cQuery += "INNER JOIN "+ RetSqlName( 'SF4' ) +" F4 ON F4.F4_FILIAL = '"+ FWxFilial( 'SF4' ) +"' AND F4.F4_CODIGO = D1.D1_TES AND F4.D_E_L_E_T_ = ' ' "
	cQuery += "WHERE D1.D1_COD     = '"+ cProduto +"' "
	cQuery += "  AND D1.D1_TIPO    = 'N' "			// Somente notas do tipo normal
	// Desconsidera empresas do grupo (lista vazia quando a filial considera transferências entre elas)
	if ! Empty( cFornSM0 )
		cQuery += "  AND D1.D1_FORNECE NOT IN ( "+ cFornSM0 +" ) "
	endif
	cQuery += "  AND D1.D1_TES     <> '"+ Space( TAMSX3( 'D1_TES' )[1] ) +"' "
	cQuery += "  AND F4.F4_DUPLIC  = 'S' "
	cQuery += "  AND D1.D_E_L_E_T_ = ' ' "

	DBUseArea( .T., 'TOPCONN', TcGenQry(,,cQuery), 'LASTD1', .F., .T. )
	if ! LASTD1->( EOF() ) .and. LASTD1->RECSD1 > 0
		
		// Posiciona no registro físico
		DBSelectArea( 'SD1' )
		SD1->( DBGoTo( LASTD1->RECSD1 ) )

		aAdd( aData, ( SD1->D1_TOTAL - SD1->D1_DESC ) / SD1->D1_QUANT /* nGetUPr */ )
		aAdd( aData, SD1->D1_QUANT /* nGetUQt */ )
		aAdd( aData, SD1->D1_EMISSAO /* dGetUDt */ )
		
		// Posiciona no cabeçalho para identificar o prazo de pagamento
		DBSelectArea( 'SF1' )
		SF1->( DBSetOrder( 1 ) )		// FILIAL + DOC + SERIE + FORNECE + LOJA + TIPO
		SF1->( DBSeek( SD1->D1_FILIAL + SD1->D1_DOC + SD1->D1_SERIE + SD1->D1_FORNECE + SD1->D1_LOJA + SD1->D1_TIPO ) )

		aAdd( aData, AllTrim(RetField( 'SE4', 1, FWxFilial("SE4") + SF1->F1_COND, "E4_DESCRI" )) /* cGetUPz */ )
		aAdd( aData, SD1->D1_DOC /* cGetNF */ )
		aAdd( aData, SD1->D1_FILIAL /* cGetUFi */ )

		DBSelectArea( 'SA2' )
		SA2->( DBSetOrder( 1 ) )		// FILIAL + COD + LOJA
		SA2->( DBSeek( FWxFilial( 'SA2' ) + SF1->F1_FORNECE + SF1->F1_LOJA ) )

		aAdd( aData, AllTrim( SA2->A2_NOME ) /* cGetUFo */ )

	endif
	LASTD1->( DBCloseArea() )

return aData


/*/{Protheus.doc} doGet
Função para criar o get de forma mais simples
@type function
@version 1.0q
@author Jean Carlos Pandolfo Saggin
@since 13/08/2024
@param nTop, numeric, posição do objeto em relação ao topo do Dlg
@param nLeft, numeric, posição do objeto em relação ao lado esquerdo do Dlg
@param bAction, codeblock, codeblock do objeto
@param oDlg, object, objeto do dialog da janela
@param nSize, numeric, tamanho do campo
@param nHeight, numeric, altura do campo
@param cPicture, character, picture do campo
@param cVar, character, string com nome da variável do objeto
@param cLabel, character, string com a label do campo
@param lEnable, logical, indica se o campo deve ficar aberto para usuário alterar os dados
@param lLblTop, logical, indica se a label deve ser exibida no topo do get ou no lado esquerdo
@return object, oGet
/*/
static function doGet( nTop, nLeft, bAction, oDlg, nSize, nHeight, cPicture, cVar, cLabel, lEnable, lLblTop, nColor )

	local oFont   := TFont():New('Courier New',,9,.T.)
	local cLbPad  := "" as character 
	local oGet    as object

	default lEnable := .T.
	default lLblTop := .F.
	default nColor  := 0

	cLbPad := iif( ValType( cLabel ) == 'C' .and. !Empty( cLabel ) .and. !lLblTop, PADR( AllTrim( cLabel ), 12, '.' ), cLabel )

	oGet := TGet():New( nTop, nLeft, bAction, oDlg, nSize, nHeight,cPicture,,nColor,Nil,,.F.,,.T. /* lPixel */,,.F.,/* bWhen */,;
						.F.,.F.,/* bChange */,/* lReadOnly */,.F.,,cVar,,,,.T.,.T.,,cLbPad, iif( lLblTop, 1, 2 ), oFont, CLR_BLUE )
	oGet:bChange := {|| someChange() }
	oGet:bWhen   := &('{|| '+iif(lEnable,'.T.','.F.')+ '}')
return oGet

/*/{Protheus.doc} lastOC
Função para retornar o valor negociado do último pedido de compra
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 13/08/2024
@param cProduto, character, ID do produto
@return numeric, nValue
/*/
static function lastOC( cProduto )
	
	local nValue := 0 as numeric
	local cQuery := "" as character
	
	cQuery := "SELECT COALESCE(MAX(C7.R_E_C_N_O_),0) RECSC7 FROM "+ RetSqlName( 'SC7' ) +" C7 "
	cQuery += "WHERE C7.C7_FILIAL  = '"+ FWxFilial( 'SC7' ) +"' "
	cQuery += "  AND C7.C7_PRODUTO = '"+ cProduto +"' "
  	cQuery += "  AND C7.D_E_L_E_T_ = ' ' " 

	DBUseArea( .T., 'TOPCONN', TcGenQry(,,cQuery), 'SC7TMP', .F., .T. )
	
	// Somente se existe nota de compra para o produto
	if SC7TMP->RECSC7 > 0
		
		// Posiciona no registro da tabela SC7
		DBSelectArea( 'SC7' )
		SC7->( DBGoTo( SC7TMP->RECSC7 ) )
		nValue := Round( SC7->C7_TOTAL / SC7->C7_QUANT, 2)

	endif
	
	SC7TMP->( DBCloseArea() )

return nValue

/*/{Protheus.doc} typesDef
Função para obter os tipos de produtos configurados como padrões para utilização na central de compras
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 09/09/2024
@return array, aTypes
/*/
static function typesDef( cTipos )
	local aTypes := {} as array
	local aAux   := StrTokArr( cTipos, '/' )
	aEval( aAux, {|x| aAdd( aTypes, Upper(AllTrim( x )) ) } )
return aTypes

/*/{Protheus.doc} getFilData
Função para obter as filiais da empresa que o usuário estiver conectado
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 11/10/2024
@return array, aFilData
/*/
static function getFilData( aSelected )
	
	local aFilData := {} as array
	local cQuery   := "" as character

	cQuery := "SELECT M0_CODFIL, M0_FILIAL, M0_CGC FROM SYS_COMPANY WHERE M0_CODIGO = '"+ cEmpAnt +"' AND D_E_L_E_T_ = ' ' "
	DBUseArea( .T., "TOPCONN", TcGenQry(,,cQuery), 'SM0TMP', .F., .T.)	
	while ! SM0TMP->(EOF())
		aAdd( aFilData, { aScan( aSelected, {|x| AllTrim( x ) == AllTrim( SM0TMP->M0_CODFIL ) } ) > 0 /* lMark */,;
							AllTrim(SM0TMP->M0_CODFIL),;
							AllTrim(SM0TMP->M0_FILIAL),;
							SM0TMP->M0_CGC } )
		SM0TMP->( DBSkip() )
	end
	SM0TMP->( DBCloseArea() )
		
return aFilData

/*/{Protheus.doc} userFil
Função para usuário selecionar as filiais que quer analisar
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 11/10/2024
@param aFiliais, array, vetor contendo as filiais da empresa em que o usuário está logado
@param aSelected, array, vetor com as filials já selecionadas
@return array, aSelected
/*/
static function userFil( aSelected )
	
	local oBrwFil as object
	local oDlgFil as object
	local aBrwFil  := getFilData( aSelected )
	local bOk      := {|| aSelected := getSelected( aBrwFil ), filPrefSv( aSelected ), oDlgFil:End() }
	local bCancel  := {|| oDlgFil:End() }
	local aButtons := {} as array
	local binit    := {|| EnchoiceBar( oDlgFil, bOk, bCancel,,@aButtons ) }
	local lMark    := .F.
	local aColumns := {} as array

	aAdd( aColumns, FWBrwColumn():New() )
	aColumns[len(aColumns)]:SetTitle( 'Filial' )
	aColumns[len(aColumns)]:SetSize( len( cFilAnt ) )
	aColumns[len(aColumns)]:SetType( 'C' )
	aColumns[len(aColumns)]:SetPicture( '@!' )
	aColumns[len(aColumns)]:SetData( {|| aBrwFil[oBrwFil:nAt][2] } )

	aAdd( aColumns, FWBrwColumn():New() )
	aColumns[len(aColumns)]:SetTitle( 'Descrição' )
	aColumns[len(aColumns)]:SetSize( 30 )
	aColumns[len(aColumns)]:SetType( 'C' )
	aColumns[len(aColumns)]:SetPicture( '@x' )
	aColumns[len(aColumns)]:SetData( {|| aBrwFil[oBrwFil:nAt][3] } )


	oDlgFil := TDialog():New( 0, 0, 400,450,'Seleção de Filiais',,,,,CLR_BLACK,CLR_WHITE,,,.T.)
	oDlgFil:lEscClose := .T.
	oBrwFil := FWBrowse():New( oDlgFil )
	oBrwFil:SetDataArray()
	oBrwFil:SetArray( aBrwFil )
	oBrwFil:DisableConfig()
	oBrwFil:DisableReport()
	oBrwFil:AddMarkColumns( {|oBrwFil| if( aBrwFil[oBrwFil:nAt][1], 'LBOK','LBNO' ) },;
							{|oBrwFil| aBrwFil[oBrwFil:nAt][1] := !aBrwFil[oBrwFil:nAt][1] },;
							{|oBrwFil| lMark := !aBrwFil[1][1], aEval( aBrwFil, {|x| x[1] := lMark } ), oBrwFil:UpdateBrowse() } )
	
	oBrwFil:SetColumns( aColumns )
	oBrwFil:Activate()						

	oDlgFil:Activate(,,,.T., {|| .T. },,bInit)

return aSelected

/*/{Protheus.doc} getSelected
Função para obter as filiais selecionadas pelo usuário
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 11/10/2024
@param aBrwFil, array, vetor com as filiais da empresa
@return array, aSelected
/*/
static function getSelected( aBrwFil )
	local aSelected := {} as array
	local nFilial   := 0 as numeric
	for nFilial := 1 to len( aBrwFil )
		if aBrwFil[nFilial][1]
			aAdd( aSelected, aBrwFil[nFilial][2] )
		endif
	next nFilial
return aSelected

/*/{Protheus.doc} filPrefCh
Chave das filiais da análise nas preferências do usuário: uma escolha por empresa e filial de acesso
@type function
@version 26.0002
@author Jean Carlos Pandolfo Saggin
@since 30/10/2026
@return character, cChave
/*/
static function filPrefCh()
return 'FILIAIS_'+ cEmpAnt +'_'+ AllTrim( cFilAnt )

/*/{Protheus.doc} filPrefLd
Lê das preferências do usuário as filiais escolhidas na última análise (por empresa e filial de acesso), mantendo
apenas as que ainda existem na empresa. Sem escolha gravada, ou sem nenhuma filial válida, devolve a filial corrente
@type function
@version 26.0002
@author Jean Carlos Pandolfo Saggin
@since 30/10/2026
@param oPrefs, object, preferências do usuário (U_JSLDPREF)
@return array, aFilSel - filiais pré-selecionadas para a análise
/*/
static function filPrefLd( oPrefs )

	local aFilSel := {} as array
	local aSalvas := {} as array
	local aFilEmp := {} as array
	local cChave  := filPrefCh() as character
	local nPos    := 0 as numeric
	local nX      := 0 as numeric

	if ValType( oPrefs ) == 'J' .and. oPrefs:hasProperty( cChave ) .and. ValType( oPrefs[cChave] ) == 'A'
		aSalvas := oPrefs[cChave]
		aFilEmp := getFilData( {} )
		for nX := 1 to len( aSalvas )
			if ValType( aSalvas[nX] ) == 'C'
				nPos := aScan( aFilEmp, {|x| x[2] == AllTrim( aSalvas[nX] ) } )
				if nPos > 0 .and. aScan( aFilSel, {|x| x == aFilEmp[nPos][2] } ) == 0
					aAdd( aFilSel, aFilEmp[nPos][2] )
				endif
			endif
		next nX
	endif

	if len( aFilSel ) == 0
		aFilSel := { cFilAnt }
	endif

return aFilSel

/*/{Protheus.doc} filPrefSv
Grava nas preferências do usuário as filiais escolhidas para a análise (por empresa e filial de acesso), para que
venham pré-selecionadas na próxima abertura da rotina. Atualiza também as preferências em memória (oUsrPref), que
são regravadas pela configuração do tamanho das colunas (U_JSPREFSV). Uma falha na gravação só é registrada no log
do servidor, sem interromper a análise
@type function
@version 26.0002
@author Jean Carlos Pandolfo Saggin
@since 30/10/2026
@param aFilSel, array, filiais selecionadas
@return logical, lSuccess
/*/
static function filPrefSv( aFilSel )

	local lSuccess := .F. as logical
	local oPrefs   as object
	local cPath    := U_JSPATHSV( 2 ) as character
	local xResult

	if Type( 'oUsrPref' ) != 'U' .and. ValType( oUsrPref ) == 'J'
		oPrefs := oUsrPref
	else
		oPrefs := U_JSLDPREF()
	endif

	if ! Empty( cPath )
		oPrefs[ filPrefCh() ] := aClone( aFilSel )
		xResult  := oPrefs:toJsonFile( cPath )
		lSuccess := ! ValType( xResult ) == 'C'
		if ! lSuccess
			FWLogMsg( 'WARN', /*cTransactionId*/, 'SMARTSUPPLY', 'GMPAICOM', '', '01', 'Filiais da análise não gravadas nas preferências do usuário: '+ xResult )
		endif
	endif

return lSuccess

/*/{Protheus.doc} JSCOLPRO
Função para retornar colunas do browse de produtos
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 11/12/2024
@param aFields, array, vetor de campos a serem incluídos no grid
@param aAlter, array, vetor de campos em que o usuário vai poder alterar os dados
@param oPrefs, object, objeto contendo as preferências de usuários
@return array, aColumns
/*/
user function JSCOLPRO( aFields, aAlter, oPrefs )

	local aColumns := {} as array
	local nX       := 0 as numeric
	local aAux     := {} as array
	local cType    := "" as character
	local aPEPNC07 := {} as array
	local cVarName := iif( isInCallStack( 'U_JSORDPRD' ), 'aData', 'aColPro' )
	local cBrwName := iif( isInCallStack( 'U_JSORDPRD' ), 'oBrw', 'oBrwPro' )

	for nX := 1 to len( aFields )
		DBSelectArea( 'SB1' )
		if SB1->( FieldPos( aFields[nX] ) ) > 0 .or. Alltrim(aFields[nX]) $ "A5_FORNECE|A5_LOJA|A5_CODPRF"
			cType := StrTran(GetSX3Cache( aFields[nX], 'X3_TIPO' ),'M','C')
			if !Empty(GetSX3Cache( aFields[nX], "X3_CBOX" ))
				aAux := StrTokArr( GetSX3Cache( aFields[nX], "X3_CBOX" ),';')
			else
				aAux := {}
			endif
			aAdd(aColumns, {;
							AllTrim(GetSX3Cache( aFields[nX], 'X3_TITULO' )),;                     	// [n][01] Título da coluna
							&("{|oBrw| " + cVarName + "[oBrw:At()]["+ cValToChar(nX+2) +"] }"),; 	// [n][02] Code-Block de carga dos dados
							StrTran(GetSX3Cache( aFields[nX], 'X3_TIPO' ),'M','C'),;                // [n][03] Tipo de dados
							AllTrim(GetSX3Cache( aFields[nX], 'X3_PICTURE' )),;                     // [n][04] Máscara
							iif( cType == "C", 1, iif( cType == "N", 2, 0 )),;                      // [n][05] Alinhamento (0=Centralizado, 1=Esquerda ou 2=Direita)
							U_JSDEFSIZ( aFields[nX], oPrefs )[1] * SIZE_FIELD,;                             	// [n][06] Tamanho
							U_JSDEFSIZ( aFields[nX], oPrefs )[2],;                         					// [n][07] Decimal
							aScan( aAlter, {|x| AllTrim(x) == aFields[nX] } ) > 0,;                 // [n][08] Indica se permite a edição
							{|| AlwaysTrue() },;                          							// [n][09] Code-Block de validação da coluna após a edição
							.F.,;                            										// [n][10] Indica se exibe imagem
							Nil,;                            										// [n][11] Code-Block de execução do duplo clique
							cVarName +"["+ cBrwName +":At()]["+cValToChar(nX+2)+"]",;               // [n][12] Variável a ser utilizada na edição (ReadVar)
							&("{|oBrw| sortCol( oBrw, "+ cVarName +", "+ cValToChar(nX+2) +" ) }"),;              					// [n][13] Code-Block de execução do clique no header
							.F.,;                            										// [n][14] Indica se a coluna está deletada
							.F.,;                            										// [n][15] Indica se a coluna será exibida nos detalhes do Browse
							aAux,;                             										// [n][16] Opções de carga dos dados (Ex: 1=Sim, 2=Não)
							aFields[nX] })                          								// [n][17] Id da coluna
		elseif aFields[nX] == 'QTDBLOQ' 
			aAdd(aColumns, {;
							'Qtd.Bloq.',;                     										// [n][01] Título da coluna
							&("{|oBrw| " + cVarName + "[oBrw:At()]["+ cValToChar(nX+2) +"] }"),; 	// [n][02] Code-Block de carga dos dados
							"N",;                													// [n][03] Tipo de dados
							PesqPict( 'SC7', 'C7_QUANT' ),;                     					// [n][04] Máscara
							2,;                      												// [n][05] Alinhamento (0=Centralizado, 1=Esquerda ou 2=Direita)
							U_JSDEFSIZ( aFields[nX], oPrefs )[1] * SIZE_FIELD,;                             	// [n][06] Tamanho
							U_JSDEFSIZ( aFields[nX], oPrefs )[2],;                         					// [n][07] Decimal
							aScan( aAlter, {|x| AllTrim(x) == aFields[nX] } ) > 0,;                 // [n][08] Indica se permite a edição
							{|| AlwaysTrue() },;                          							// [n][09] Code-Block de validação da coluna após a edição
							.F.,;                            										// [n][10] Indica se exibe imagem
							Nil,;                            										// [n][11] Code-Block de execução do duplo clique
							cVarName +"["+ cBrwName +":At()]["+cValToChar(nX+2)+"]",;               // [n][12] Variável a ser utilizada na edição (ReadVar)
							&("{|oBrw| sortCol( oBrw, "+ cVarName +", "+ cValToChar(nX+2) +" ) }"),;              					// [n][13] Code-Block de execução do clique no header
							.F.,;                            										// [n][14] Indica se a coluna está deletada
							.F.,;                            										// [n][15] Indica se a coluna será exibida nos detalhes do Browse
							{},;                             										// [n][16] Opções de carga dos dados (Ex: 1=Sim, 2=Não)
							aFields[nX] })                          								// [n][17] Id da coluna
		elseif aFields[nX] == 'NECCOMP'
			aAdd(aColumns, {;
							'Sug.Compra',;                     										// [n][01] Título da coluna
							&("{|oBrw| " + cVarName + "[oBrw:At()]["+ cValToChar(nX+2) +"] }"),; 	// [n][02] Code-Block de carga dos dados
							"N",;                													// [n][03] Tipo de dados
							PesqPict( 'SC7', 'C7_QUANT' ),;                     					// [n][04] Máscara
							2,;                      												// [n][05] Alinhamento (0=Centralizado, 1=Esquerda ou 2=Direita)
							U_JSDEFSIZ( aFields[nX], oPrefs )[1] * SIZE_FIELD,;                        // [n][06] Tamanho
							U_JSDEFSIZ( aFields[nX], oPrefs )[2],;                         			// [n][07] Decimal
							aScan( aAlter, {|x| AllTrim(x) == aFields[nX] } ) > 0,;                 // [n][08] Indica se permite a edição
							{|| AlwaysTrue() },;                          							// [n][09] Code-Block de validação da coluna após a edição
							.F.,;                            										// [n][10] Indica se exibe imagem
							Nil,;                            										// [n][11] Code-Block de execução do duplo clique
							cVarName +"["+ cBrwName +":At()]["+cValToChar(nX+2)+"]",;               // [n][12] Variável a ser utilizada na edição (ReadVar)
							&("{|oBrw| sortCol( oBrw, "+ cVarName +", "+ cValToChar(nX+2) +" ) }"),;              					// [n][13] Code-Block de execução do clique no header
							.F.,;                            										// [n][14] Indica se a coluna está deletada
							.F.,;                            										// [n][15] Indica se a coluna será exibida nos detalhes do Browse
							{},;                             										// [n][16] Opções de carga dos dados (Ex: 1=Sim, 2=Não)
							aFields[nX] })                          								// [n][17] Id da coluna
		elseif aFields[nX] == 'ORIGCALC'
			aAdd(aColumns, {;
							'Origem Calc.',;                     									// [n][01] Título da coluna
							&("{|oBrw| " + cVarName + "[oBrw:At()]["+ cValToChar(nX+2) +"] }"),; 	// [n][02] Code-Block de carga dos dados
							"C",;                													// [n][03] Tipo de dados
							'@!',;                     												// [n][04] Máscara
							0,;                      												// [n][05] Alinhamento (0=Centralizado, 1=Esquerda ou 2=Direita)
							U_JSDEFSIZ( aFields[nX], oPrefs )[1] * SIZE_FIELD,;                        // [n][06] Tamanho
							U_JSDEFSIZ( aFields[nX], oPrefs )[2],;                         			// [n][07] Decimal
							.F.,;                 													// [n][08] Indica se permite a edição
							{|| AlwaysTrue() },;                          							// [n][09] Code-Block de validação da coluna após a edição
							.F.,;                            										// [n][10] Indica se exibe imagem
							Nil,;                            										// [n][11] Code-Block de execução do duplo clique
							cVarName +"["+ cBrwName +":At()]["+cValToChar(nX+2)+"]",;               // [n][12] Variável a ser utilizada na edição (ReadVar)
							&("{|oBrw| sortCol( oBrw, "+ cVarName +", "+ cValToChar(nX+2) +" ) }"),;              					// [n][13] Code-Block de execução do clique no header
							.F.,;                            										// [n][14] Indica se a coluna está deletada
							.F.,;                            										// [n][15] Indica se a coluna será exibida nos detalhes do Browse
							{'E=Estrutura','C=Consumo','P=Parcial'},;								// [n][16] Opções de carga dos dados (Ex: 1=Sim, 2=Não)
							aFields[nX] })                          								// [n][17] Id da coluna
		elseif aFields[nX] == 'QTDSOL'
			aAdd(aColumns, {;
							'Qtd.Solic.',;                     										// [n][01] Título da coluna
							&("{|oBrw| " + cVarName + "[oBrw:At()]["+ cValToChar(nX+2) +"] }"),; 	// [n][02] Code-Block de carga dos dados
							"N",;                													// [n][03] Tipo de dados
							"@E 999,999,999",;                     									// [n][04] Máscara
							2,;                      												// [n][05] Alinhamento (0=Centralizado, 1=Esquerda ou 2=Direita)
							U_JSDEFSIZ( aFields[nX], oPrefs )[1] * SIZE_FIELD,;                        // [n][06] Tamanho
							U_JSDEFSIZ( aFields[nX], oPrefs )[2],;                         			// [n][07] Decimal
							aScan( aAlter, {|x| AllTrim(x) == aFields[nX] } ) > 0,;                 // [n][08] Indica se permite a edição
							{|| AlwaysTrue() },;                          							// [n][09] Code-Block de validação da coluna após a edição
							.F.,;                            										// [n][10] Indica se exibe imagem
							Nil,;                            										// [n][11] Code-Block de execução do duplo clique
							 cVarName +"["+ cBrwName +":At()]["+cValToChar(nX+2)+"]",;              // [n][12] Variável a ser utilizada na edição (ReadVar)
							&("{|oBrw| sortCol( oBrw, "+ cVarName +", "+ cValToChar(nX+2) +" ) }"),;              					// [n][13] Code-Block de execução do clique no header
							.F.,;                            										// [n][14] Indica se a coluna está deletada
							.F.,;                            										// [n][15] Indica se a coluna será exibida nos detalhes do Browse
							{},;                             										// [n][16] Opções de carga dos dados (Ex: 1=Sim, 2=Não)
							aFields[nX] })                          								// [n][17] Id da coluna
		elseif aFields[nX] == 'ORDPROD'
			aAdd(aColumns, {;
							'Em Prod.',;                     										// [n][01] Título da coluna
							&("{|oBrw| " + cVarName + "[oBrw:At()]["+ cValToChar(nX+2) +"] }"),; 	// [n][02] Code-Block de carga dos dados
							"N",;                													// [n][03] Tipo de dados
							PesqPict('SC2', 'C2_QUANT'),;                     						// [n][04] Máscara
							2,;                      												// [n][05] Alinhamento (0=Centralizado, 1=Esquerda ou 2=Direita)
							U_JSDEFSIZ( aFields[nX], oPrefs )[1] * SIZE_FIELD,;                        // [n][06] Tamanho
							U_JSDEFSIZ( aFields[nX], oPrefs )[2],;                         			// [n][07] Decimal
							aScan( aAlter, {|x| AllTrim(x) == aFields[nX] } ) > 0,;                 // [n][08] Indica se permite a edição
							{|| AlwaysTrue() },;                          							// [n][09] Code-Block de validação da coluna após a edição
							.F.,;                            										// [n][10] Indica se exibe imagem
							Nil,;                            										// [n][11] Code-Block de execução do duplo clique
							 cVarName +"["+ cBrwName +":At()]["+cValToChar(nX+2)+"]",;              // [n][12] Variável a ser utilizada na edição (ReadVar)
							&("{|oBrw| sortCol( oBrw, "+ cVarName +", "+ cValToChar(nX+2) +" ) }"),;              					// [n][13] Code-Block de execução do clique no header
							.F.,;                            										// [n][14] Indica se a coluna está deletada
							.F.,;                            										// [n][15] Indica se a coluna será exibida nos detalhes do Browse
							{},;                             										// [n][16] Opções de carga dos dados (Ex: 1=Sim, 2=Não)
							aFields[nX] })                          								// [n][17] Id da coluna
		elseif aFields[nX] == 'PRCNEGOC'
			aAdd(aColumns, {;
							'Prç.Neg.',;                     										// [n][01] Título da coluna
							&("{|oBrw| "+ cVarName +"[oBrw:At()]["+ cValToChar(nX+2) +"] }"),; 		// [n][02] Code-Block de carga dos dados
							"N",;                													// [n][03] Tipo de dados
							PesqPict("SC7", "C7_PRECO"),;                     						// [n][04] Máscara
							2,;                      												// [n][05] Alinhamento (0=Centralizado, 1=Esquerda ou 2=Direita)
							U_JSDEFSIZ( aFields[nX], oPrefs )[1] * SIZE_FIELD,;                        // [n][06] Tamanho
							U_JSDEFSIZ( aFields[nX], oPrefs )[2],;                         			// [n][07] Decimal
							aScan( aAlter, {|x| AllTrim(x) == aFields[nX] } ) > 0,;                 // [n][08] Indica se permite a edição
							{|| AlwaysTrue() },;                          							// [n][09] Code-Block de validação da coluna após a edição
							.F.,;                            										// [n][10] Indica se exibe imagem
							Nil,;                            										// [n][11] Code-Block de execução do duplo clique
							cVarName +"["+ cBrwName +":At()]["+cValToChar(nX+2)+"]",;               // [n][12] Variável a ser utilizada na edição (ReadVar)
							&("{|oBrw| sortCol( oBrw, "+ cVarName +", "+ cValToChar(nX+2) +" ) }"),;              					// [n][13] Code-Block de execução do clique no header
							.F.,;                            										// [n][14] Indica se a coluna está deletada
							.F.,;                            										// [n][15] Indica se a coluna será exibida nos detalhes do Browse
							{},;                             										// [n][16] Opções de carga dos dados (Ex: 1=Sim, 2=Não)
							aFields[nX] })                          								// [n][17] Id da coluna
		elseif aFields[nX] == "ULTPRECO"
			aAdd(aColumns, {;
							'Ult.Prç.',;                     										// [n][01] Título da coluna
							&("{|oBrw| " + cVarName + "[oBrw:At()]["+ cValToChar(nX+2) +"] }"),; 	// [n][02] Code-Block de carga dos dados
							"N",;                													// [n][03] Tipo de dados
							PesqPict("SC7", "C7_PRECO"),;                     						// [n][04] Máscara
							2,;                      												// [n][05] Alinhamento (0=Centralizado, 1=Esquerda ou 2=Direita)
							U_JSDEFSIZ( aFields[nX], oPrefs )[1] * SIZE_FIELD,;						// [n][06] Tamanho
							U_JSDEFSIZ( aFields[nX], oPrefs )[2],;									// [n][07] Decimal
							aScan( aAlter, {|x| AllTrim(x) == aFields[nX] } ) > 0,;                 // [n][08] Indica se permite a edição
							{|| AlwaysTrue() },;                          							// [n][09] Code-Block de validação da coluna após a edição
							.F.,;                            										// [n][10] Indica se exibe imagem
							Nil,;                            										// [n][11] Code-Block de execução do duplo clique
							 cVarName +"["+ cBrwName +":At()]["+cValToChar(nX+2)+"]",;				// [n][12] Variável a ser utilizada na edição (ReadVar)
							&("{|oBrw| sortCol( oBrw, "+ cVarName +", "+ cValToChar(nX+2) +" ) }"),;              					// [n][13] Code-Block de execução do clique no header
							.F.,;                            										// [n][14] Indica se a coluna está deletada
							.F.,;                            										// [n][15] Indica se a coluna será exibida nos detalhes do Browse
							{},;                             										// [n][16] Opções de carga dos dados (Ex: 1=Sim, 2=Não)
							aFields[nX] })                          								// [n][17] Id da coluna
		elseif aFields[nX] == "PRCVEN"
			aAdd(aColumns, {;
							'Prc.Venda',;                     										// [n][01] Título da coluna
							&("{|oBrw| " + cVarName + "[oBrw:At()]["+ cValToChar(nX+2) +"] }"),;	// [n][02] Code-Block de carga dos dados
							"N",;                													// [n][03] Tipo de dados
							PesqPict("SC6", "C6_PRUNIT"),;                     						// [n][04] Máscara
							2,;                      												// [n][05] Alinhamento (0=Centralizado, 1=Esquerda ou 2=Direita)
							U_JSDEFSIZ( aFields[nX], oPrefs )[1] * SIZE_FIELD,;						// [n][06] Tamanho
							U_JSDEFSIZ( aFields[nX], oPrefs )[2],;									// [n][07] Decimal
							aScan( aAlter, {|x| AllTrim(x) == aFields[nX] } ) > 0,;                 // [n][08] Indica se permite a edição
							{|| AlwaysTrue() },;                          							// [n][09] Code-Block de validação da coluna após a edição
							.F.,;                            										// [n][10] Indica se exibe imagem
							Nil,;                            										// [n][11] Code-Block de execução do duplo clique
							 cVarName +"["+ cBrwName +":At()]["+cValToChar(nX+2)+"]",;              // [n][12] Variável a ser utilizada na edição (ReadVar)
							&("{|oBrw| sortCol( oBrw, "+ cVarName +", "+ cValToChar(nX+2) +" ) }"),;              					// [n][13] Code-Block de execução do clique no header
							.F.,;                            										// [n][14] Indica se a coluna está deletada
							.F.,;                            										// [n][15] Indica se a coluna será exibida nos detalhes do Browse
							{},;                             										// [n][16] Opções de carga dos dados (Ex: 1=Sim, 2=Não)
							aFields[nX] })                          								// [n][17] Id da coluna
		elseif aFields[nX] == 'CONSMED'
			aAdd(aColumns, {;
							'Cons.Med.',;                     										// [n][01] Título da coluna
							&("{|oBrw| " + cVarName + "[oBrw:At()]["+ cValToChar(nX+2) +"] }"),;	// [n][02] Code-Block de carga dos dados
							"N",;                													// [n][03] Tipo de dados
							"@E 9,999,999.9999",;                     								// [n][04] Máscara
							2,;                      												// [n][05] Alinhamento (0=Centralizado, 1=Esquerda ou 2=Direita)
							U_JSDEFSIZ( aFields[nX], oPrefs )[1] * SIZE_FIELD,;						// [n][06] Tamanho
							U_JSDEFSIZ( aFields[nX], oPrefs )[2],;									// [n][07] Decimal
							aScan( aAlter, {|x| AllTrim(x) == aFields[nX] } ) > 0,;                 // [n][08] Indica se permite a edição
							{|| AlwaysTrue() },;                          							// [n][09] Code-Block de validação da coluna após a edição
							.F.,;                            										// [n][10] Indica se exibe imagem
							Nil,;                            										// [n][11] Code-Block de execução do duplo clique
							 cVarName +"["+ cBrwName +":At()]["+cValToChar(nX+2)+"]",;              // [n][12] Variável a ser utilizada na edição (ReadVar)
							&("{|oBrw| sortCol( oBrw, "+ cVarName +", "+ cValToChar(nX+2) +" ) }"),;              					// [n][13] Code-Block de execução do clique no header
							.F.,;                            										// [n][14] Indica se a coluna está deletada
							.F.,;                            										// [n][15] Indica se a coluna será exibida nos detalhes do Browse
							{},;                             										// [n][16] Opções de carga dos dados (Ex: 1=Sim, 2=Não)
							aFields[nX] })                          								// [n][17] Id da coluna

		elseif aFields[nX] == 'DURACAO'
			aAdd(aColumns, {;
							'Duração',;                     										// [n][01] Título da coluna
							&("{|oBrw| " + cVarName + "[oBrw:At()]["+ cValToChar(nX+2) +"] }"),; 				// [n][02] Code-Block de carga dos dados
							"N",;                													// [n][03] Tipo de dados
							"@E 999",;                     											// [n][04] Máscara
							2,;                      												// [n][05] Alinhamento (0=Centralizado, 1=Esquerda ou 2=Direita)
							U_JSDEFSIZ( aFields[nX], oPrefs )[1] * SIZE_FIELD,;                             	// [n][06] Tamanho
							U_JSDEFSIZ( aFields[nX], oPrefs )[2],;                         					// [n][07] Decimal
							aScan( aAlter, {|x| AllTrim(x) == aFields[nX] } ) > 0,;                 // [n][08] Indica se permite a edição
							{|| AlwaysTrue() },;                          							// [n][09] Code-Block de validação da coluna após a edição
							.F.,;                            										// [n][10] Indica se exibe imagem
							Nil,;                            										// [n][11] Code-Block de execução do duplo clique
							 cVarName +"["+ cBrwName +":At()]["+cValToChar(nX+2)+"]",;                    		// [n][12] Variável a ser utilizada na edição (ReadVar)
							&("{|oBrw| sortCol( oBrw, "+ cVarName +", "+ cValToChar(nX+2) +" ) }"),;              					// [n][13] Code-Block de execução do clique no header
							.F.,;                            										// [n][14] Indica se a coluna está deletada
							.F.,;                            										// [n][15] Indica se a coluna será exibida nos detalhes do Browse
							{},;                             										// [n][16] Opções de carga dos dados (Ex: 1=Sim, 2=Não)
							aFields[nX] })                          								// [n][17] Id da coluna
		elseif aFields[nX] == 'DURAPRV'
			aAdd(aColumns, {;
							'Dur.s/L.T.',;                     										// [n][01] Título da coluna
							&("{|oBrw| " + cVarName + "[oBrw:At()]["+ cValToChar(nX+2) +"] }"),; 				// [n][02] Code-Block de carga dos dados
							"N",;                													// [n][03] Tipo de dados
							"@E 999",;                     											// [n][04] Máscara
							2,;                      												// [n][05] Alinhamento (0=Centralizado, 1=Esquerda ou 2=Direita)
							U_JSDEFSIZ( aFields[nX], oPrefs )[1] * SIZE_FIELD,;                             	// [n][06] Tamanho
							U_JSDEFSIZ( aFields[nX], oPrefs )[2],;                         					// [n][07] Decimal
							aScan( aAlter, {|x| AllTrim(x) == aFields[nX] } ) > 0,;                 // [n][08] Indica se permite a edição
							{|| AlwaysTrue() },;                          							// [n][09] Code-Block de validação da coluna após a edição
							.F.,;                            										// [n][10] Indica se exibe imagem
							Nil,;                            										// [n][11] Code-Block de execução do duplo clique
							cVarName +"["+ cBrwName +":At()]["+cValToChar(nX+2)+"]",;                    		// [n][12] Variável a ser utilizada na edição (ReadVar)
							&("{|oBrw| sortCol( oBrw, "+ cVarName +", "+ cValToChar(nX+2) +" ) }"),;              					// [n][13] Code-Block de execução do clique no header
							.F.,;                            										// [n][14] Indica se a coluna está deletada
							.F.,;                            										// [n][15] Indica se a coluna será exibida nos detalhes do Browse
							{},;                             										// [n][16] Opções de carga dos dados (Ex: 1=Sim, 2=Não)
							aFields[nX] })                          								// [n][17] Id da coluna
		elseif aFields[nX] == 'ESTOQUE'
			aAdd(aColumns, {;
							'Sld.Atual',;                     										// [n][01] Título da coluna
							&("{|oBrw| " + cVarName + "[oBrw:At()]["+ cValToChar(nX+2) +"] }"),; 				// [n][02] Code-Block de carga dos dados
							"N",;                													// [n][03] Tipo de dados
							AllTrim(GetSX3Cache("B2_QATU", "X3_PICTURE")),;                     	// [n][04] Máscara
							2,;                      												// [n][05] Alinhamento (0=Centralizado, 1=Esquerda ou 2=Direita)
							U_JSDEFSIZ( aFields[nX], oPrefs )[1] * SIZE_FIELD,;                             		// [n][06] Tamanho
							U_JSDEFSIZ( aFields[nX], oPrefs )[2],;                         			// [n][07] Decimal
							aScan( aAlter, {|x| AllTrim(x) == aFields[nX] } ) > 0,;                 // [n][08] Indica se permite a edição
							{|| AlwaysTrue() },;                          							// [n][09] Code-Block de validação da coluna após a edição
							.F.,;                            										// [n][10] Indica se exibe imagem
							Nil,;                            										// [n][11] Code-Block de execução do duplo clique
							cVarName +"["+ cBrwName +":At()]["+cValToChar(nX+2)+"]",;                    		// [n][12] Variável a ser utilizada na edição (ReadVar)
							&("{|oBrw| sortCol( oBrw, "+ cVarName +", "+ cValToChar(nX+2) +" ) }"),;              					// [n][13] Code-Block de execução do clique no header
							.F.,;                            										// [n][14] Indica se a coluna está deletada
							.F.,;                            										// [n][15] Indica se a coluna será exibida nos detalhes do Browse
							{},;                             										// [n][16] Opções de carga dos dados (Ex: 1=Sim, 2=Não)
							aFields[nX] })                          								// [n][17] Id da coluna
		elseif aFields[nX] == 'EMPENHO'
			aAdd(aColumns, {;
							'Empenho',;                     										// [n][01] Título da coluna
							&("{|oBrw| " + cVarName + "[oBrw:At()]["+ cValToChar(nX+2) +"] }"),; 				// [n][02] Code-Block de carga dos dados
							"N",;                													// [n][03] Tipo de dados
							AllTrim(GetSX3Cache("B2_RESERVA", "X3_PICTURE")),;                     	// [n][04] Máscara
							2,;                      												// [n][05] Alinhamento (0=Centralizado, 1=Esquerda ou 2=Direita)
							U_JSDEFSIZ( aFields[nX], oPrefs )[1] * SIZE_FIELD,;                             	// [n][06] Tamanho
							U_JSDEFSIZ( aFields[nX], oPrefs )[2],;                         					// [n][07] Decimal
							aScan( aAlter, {|x| AllTrim(x) == aFields[nX] } ) > 0,;                 // [n][08] Indica se permite a edição
							{|| AlwaysTrue() },;                          							// [n][09] Code-Block de validação da coluna após a edição
							.F.,;                            										// [n][10] Indica se exibe imagem
							Nil,;                            										// [n][11] Code-Block de execução do duplo clique
							cVarName +"["+ cBrwName +":At()]["+cValToChar(nX+2)+"]",;                    		// [n][12] Variável a ser utilizada na edição (ReadVar)
							&("{|oBrw| sortCol( oBrw, "+ cVarName +", "+ cValToChar(nX+2) +" ) }"),;              					// [n][13] Code-Block de execução do clique no header
							.F.,;                            										// [n][14] Indica se a coluna está deletada
							.F.,;                            										// [n][15] Indica se a coluna será exibida nos detalhes do Browse
							{},;                             										// [n][16] Opções de carga dos dados (Ex: 1=Sim, 2=Não)
							aFields[nX] })                          								// [n][17] Id da coluna
		elseif aFields[nX] == 'QTDCOMP'
			aAdd(aColumns, {;
							'Qt.Compr',;                     										// [n][01] Título da coluna
							&("{|oBrw| " + cVarName + "[oBrw:At()]["+ cValToChar(nX+2) +"] }"),; 				// [n][02] Code-Block de carga dos dados
							"N",;                													// [n][03] Tipo de dados
							AllTrim(GetSX3Cache("C7_QUANT", "X3_PICTURE")),;                     	// [n][04] Máscara
							2,;                      												// [n][05] Alinhamento (0=Centralizado, 1=Esquerda ou 2=Direita)
							U_JSDEFSIZ( aFields[nX], oPrefs )[1] * SIZE_FIELD,;                             	// [n][06] Tamanho
							U_JSDEFSIZ( aFields[nX], oPrefs )[2],;                         					// [n][07] Decimal
							aScan( aAlter, {|x| AllTrim(x) == aFields[nX] } ) > 0,;                 // [n][08] Indica se permite a edição
							{|| AlwaysTrue() },;                          							// [n][09] Code-Block de validação da coluna após a edição
							.F.,;                            										// [n][10] Indica se exibe imagem
							Nil,;                            										// [n][11] Code-Block de execução do duplo clique
							cVarName +"["+ cBrwName +":At()]["+cValToChar(nX+2)+"]",;                    		// [n][12] Variável a ser utilizada na edição (ReadVar)
							&("{|oBrw| sortCol( oBrw, "+ cVarName +", "+ cValToChar(nX+2) +" ) }"),;              					// [n][13] Code-Block de execução do clique no header
							.F.,;                            										// [n][14] Indica se a coluna está deletada
							.F.,;                            										// [n][15] Indica se a coluna será exibida nos detalhes do Browse
							{},;                             										// [n][16] Opções de carga dos dados (Ex: 1=Sim, 2=Não)
							aFields[nX] })                          								// [n][17] Id da coluna
		Elseif aFields[nX] == 'LEADTIME'
			aAdd(aColumns, {;
							'Ld.Time',;                     										// [n][01] Título da coluna
							&("{|oBrw| " + cVarName + "[oBrw:At()]["+ cValToChar(nX+2) +"] }"),; 				// [n][02] Code-Block de carga dos dados
							"N",;                													// [n][03] Tipo de dados
							AllTrim(GetSX3Cache("B1_PE", "X3_PICTURE")),;                     		// [n][04] Máscara
							2,;                      												// [n][05] Alinhamento (0=Centralizado, 1=Esquerda ou 2=Direita)
							U_JSDEFSIZ( aFields[nX], oPrefs )[1] * SIZE_FIELD,;                             	// [n][06] Tamanho
							U_JSDEFSIZ( aFields[nX], oPrefs )[2],;                         					// [n][07] Decimal
							aScan( aAlter, {|x| AllTrim(x) == aFields[nX] } ) > 0,;                 // [n][08] Indica se permite a edição
							{|| AlwaysTrue() },;                          							// [n][09] Code-Block de validação da coluna após a edição
							.F.,;                            										// [n][10] Indica se exibe imagem
							Nil,;                            										// [n][11] Code-Block de execução do duplo clique
							cVarName +"["+ cBrwName +":At()]["+cValToChar(nX+2)+"]",;                    		// [n][12] Variável a ser utilizada na edição (ReadVar)
							&("{|oBrw| sortCol( oBrw, "+ cVarName +", "+ cValToChar(nX+2) +" ) }"),;              					// [n][13] Code-Block de execução do clique no header
							.F.,;                            										// [n][14] Indica se a coluna está deletada
							.F.,;                            										// [n][15] Indica se a coluna será exibida nos detalhes do Browse
							{},;                             										// [n][16] Opções de carga dos dados (Ex: 1=Sim, 2=Não)
							aFields[nX] })                          								// [n][17] Id da coluna
		elseif aFields[nX] == 'TPLDTIME'
			aAdd(aColumns, {;
							'Tp.Ld.T',;                     										// [n][01] Título da coluna
							&("{|oBrw| " + cVarName + "[oBrw:At()]["+ cValToChar(nX+2) +"] }"),; 				// [n][02] Code-Block de carga dos dados
							"C",;                													// [n][03] Tipo de dados
							"@x",;                     												// [n][04] Máscara
							0,;                      												// [n][05] Alinhamento (0=Centralizado, 1=Esquerda ou 2=Direita)
							U_JSDEFSIZ( aFields[nX], oPrefs )[1] * SIZE_FIELD,;                             	// [n][06] Tamanho
							U_JSDEFSIZ( aFields[nX], oPrefs )[2],;                         					// [n][07] Decimal
							aScan( aAlter, {|x| AllTrim(x) == aFields[nX] } ) > 0,;                 // [n][08] Indica se permite a edição
							{|| AlwaysTrue() },;                          							// [n][09] Code-Block de validação da coluna após a edição
							.F.,;                            										// [n][10] Indica se exibe imagem
							Nil,;                            										// [n][11] Code-Block de execução do duplo clique
							cVarName +"["+ cBrwName +":At()]["+cValToChar(nX+2)+"]",;                    		// [n][12] Variável a ser utilizada na edição (ReadVar)
							&("{|oBrw| sortCol( oBrw, "+ cVarName +", "+ cValToChar(nX+2) +" ) }"),;              					// [n][13] Code-Block de execução do clique no header
							.F.,;                            										// [n][14] Indica se a coluna está deletada
							.F.,;                            										// [n][15] Indica se a coluna será exibida nos detalhes do Browse
							{"C=Calculado","F=Fornecedor","P=Produto"},;                            // [n][16] Opções de carga dos dados (Ex: 1=Sim, 2=Não)
							aFields[nX] })                          								// [n][17] Id da coluna
		elseif aFields[nX] == 'PREVENT'
			aAdd(aColumns, {;
							'Prev.Entr.',;                     										// [n][01] Título da coluna
							&("{|oBrw| " + cVarName + "[oBrw:At()]["+ cValToChar(nX+2) +"] }"),; 	// [n][02] Code-Block de carga dos dados
							"D",;                													// [n][03] Tipo de dados
							Nil,;                     												// [n][04] Máscara
							0,;                      												// [n][05] Alinhamento (0=Centralizado, 1=Esquerda ou 2=Direita)
							U_JSDEFSIZ( aFields[nX], oPrefs )[1] * SIZE_FIELD,;                             	// [n][06] Tamanho
							U_JSDEFSIZ( aFields[nX], oPrefs )[2],;                         					// [n][07] Decimal
							aScan( aAlter, {|x| AllTrim(x) == aFields[nX] } ) > 0,;                 // [n][08] Indica se permite a edição
							{|| AlwaysTrue() },;                          							// [n][09] Code-Block de validação da coluna após a edição
							.F.,;                            										// [n][10] Indica se exibe imagem
							Nil,;                            										// [n][11] Code-Block de execução do duplo clique
							cVarName +"["+ cBrwName +":At()]["+cValToChar(nX+2)+"]",;               // [n][12] Variável a ser utilizada na edição (ReadVar)
							&("{|oBrw| sortCol( oBrw, "+ cVarName +", "+ cValToChar(nX+2) +" ) }"),;              					// [n][13] Code-Block de execução do clique no header
							.F.,;                            										// [n][14] Indica se a coluna está deletada
							.F.,;                            										// [n][15] Indica se a coluna será exibida nos detalhes do Browse
							{},; 										                            // [n][16] Opções de carga dos dados (Ex: 1=Sim, 2=Não)
							aFields[nX] })                          								// [n][17] Id da coluna
		elseif aFields[nX] == 'ULTENT'
			aAdd(aColumns, {;
							'Ult.Entr.',;                     										// [n][01] Título da coluna
							&("{|oBrw| " + cVarName + "[oBrw:At()]["+ cValToChar(nX+2) +"] }"),; 	// [n][02] Code-Block de carga dos dados
							"D",;                													// [n][03] Tipo de dados
							Nil,;                     												// [n][04] Máscara
							0,;                      												// [n][05] Alinhamento (0=Centralizado, 1=Esquerda ou 2=Direita)
							U_JSDEFSIZ( aFields[nX], oPrefs )[1] * SIZE_FIELD,;                             	// [n][06] Tamanho
							U_JSDEFSIZ( aFields[nX], oPrefs )[2],;                         					// [n][07] Decimal
							.F.,;                            										// [n][08] Indica se permite a edição
							{|| AlwaysTrue() },;                          							// [n][09] Code-Block de validação da coluna após a edição
							.F.,;                            										// [n][10] Indica se exibe imagem
							Nil,;                            										// [n][11] Code-Block de execução do duplo clique
							cVarName +"["+ cBrwName +":At()]["+cValToChar(nX+2)+"]",;               // [n][12] Variável a ser utilizada na edição (ReadVar)
							&("{|oBrw| sortCol( oBrw, "+ cVarName +", "+ cValToChar(nX+2) +" ) }"),;	// [n][13] Code-Block de execução do clique no header
							.F.,;                            										// [n][14] Indica se a coluna está deletada
							.F.,;                            										// [n][15] Indica se a coluna será exibida nos detalhes do Browse
							{},; 										                            // [n][16] Opções de carga dos dados (Ex: 1=Sim, 2=Não)
							aFields[nX] })                          								// [n][17] Id da coluna
		elseif aFields[nX] == 'QTDULT'
			aAdd(aColumns, {;
							'Qtd.Ult.Ent.',;                   										// [n][01] Título da coluna
							&("{|oBrw| " + cVarName + "[oBrw:At()]["+ cValToChar(nX+2) +"] }"),; 	// [n][02] Code-Block de carga dos dados
							"N",;                													// [n][03] Tipo de dados
							PesqPict( 'SD1', 'D1_QUANT' ),;                     					// [n][04] Máscara
							2,;                      												// [n][05] Alinhamento (0=Centralizado, 1=Esquerda ou 2=Direita)
							U_JSDEFSIZ( aFields[nX], oPrefs )[1] * SIZE_FIELD,;                             	// [n][06] Tamanho
							U_JSDEFSIZ( aFields[nX], oPrefs )[2],;                         					// [n][07] Decimal
							.F.,;                            										// [n][08] Indica se permite a edição
							{|| AlwaysTrue() },;                          							// [n][09] Code-Block de validação da coluna após a edição
							.F.,;                            										// [n][10] Indica se exibe imagem
							Nil,;                            										// [n][11] Code-Block de execução do duplo clique
							cVarName +"["+ cBrwName +":At()]["+cValToChar(nX+2)+"]",;               // [n][12] Variável a ser utilizada na edição (ReadVar)
							&("{|oBrw| sortCol( oBrw, "+ cVarName +", "+ cValToChar(nX+2) +" ) }"),;	// [n][13] Code-Block de execução do clique no header
							.F.,;                            										// [n][14] Indica se a coluna está deletada
							.F.,;                            										// [n][15] Indica se a coluna será exibida nos detalhes do Browse
							{},; 										                            // [n][16] Opções de carga dos dados (Ex: 1=Sim, 2=Não)
							aFields[nX] })                          								// [n][17] Id da coluna
		endif
	next nX

	// Aplica título personalizado pelo usuário (preferências), quando existir, sobre o título padrão de cada coluna
	aEval( aColumns, {|x| x[01] := U_JSDEFTIT( x[len(x)], x[01], oPrefs ) } )

	// Ponto de entrada para personalização das colunas do browse de produtos
	// Nele são permitidas várias alterações, desde que, o tamanho do vetor retornado seja o mesmo, ou seja,
	// Não se pode adicionar ou remover campos, apenas editá-los
	if ExistBlock( 'PEPNC07' )
		aPEPNC07 := Execblock( 'PEPNC07', .F., .F., { aClone( aColumns ) } )
		if ValType( aPEPNC07 ) == 'A' .and. len( aPEPNC07 ) == len( aColumns )
			aColumns := aPEPNC07
		endif
	endif

return aColumns

/*/{Protheus.doc} writeWF
Cria automaticamente o arquivo base para dispato de workflow do processo padrão do sistema para envio do pedido ao fornecedor
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 11/15/2024
@param cFileWF, character, caminho absoluto onde o arquivo .html deve ser gravado
@return logical, lSuccess
/*/
static function writeWF( cFileWF )

	local lSuccess := .F. as logical
	local oFile           as object
	local cFile    := ""  as character
	local cEOL     := chr(13)+chr(10)

	cFile := "<html>" + cEOL
	cFile += "	<head>" + cEOL
	cFile += '		<meta charset="windows-1252">' + cEOL
	cFile += '		<meta charset="UTF-8">'+ cEOL
	cFile += '		<style>' + cEOL
	cFile += '			body{' + cEOL
	cFile += '				width: 			700px;' + cEOL
	cFile += "				font:			normal normal normal 14px 'open sans', sans-serif;"+ cEOL
	cFile += '			}'+ cEOL
			
	cFile += '			h1 {'
	cFile += "				font: 			normal normal normal 22px 'open sans', sans-serif;" + cEOL
	cFIle += '				color: 			rgb(0, 136, 203);' + cEOL
	cFile += '				padding-top: 	3px;'
	cFile += '				padding-bottom:	3px;' + cEOL
	cFile += '			}' + cEOL
			
	cFile += '			h2 {' + cEOL
	cFile += "				font: 			normal normal normal 14px 'open sans', sans-serif;" + cEOL
	cFile += "			}" + cEOL
			
	cFile += '			table{' + cEOL
	cFile += "				font:			normal normal normal 14px 'open sans', sans-serif;"+ cEOL
	cFile += "				text-align: 	left" + cEOL
	cFile += "				border-width: 	0px;"+ cEOL
				
	cFile += '			}'+ cEOL

	cFile += "			thead{"+ cEOL
	cFile += "				font:			normal normal normal 14px 'open sans', sans-serif;"+ cEOL
	cFile += "				background:		Gray;"+ cEOL
	cFile += "				color:			White;"+ cEOL
	cFile += "				text-align: 	left;"+ cEOL
	cFile += "				border-width: 	0px;"+ cEOL
	cFile += "			}"+ cEOL
			
	cFile += "			.grid{"+ cEOL
	cFile += "				border-top: 	solid rgb(0, 136, 203) 2px; "+ cEOL
	cFile += "				padding-top:	10px;"+ cEOL
	cFile += "				padding-bottom:	5px;"+ cEOL
	cFile += "				margin-top:		10px;"+ cEOL
	cFile += "			}"+ cEOL
	cFile += "		</style>"+ cEOL
	cFile += "	</head>"+ cEOL
	
	cFile += "	<body>"+ cEOL
	cFile += '	<div styele="width:700px;font:normal normal normal 14px '+"'open sans'"+', sans-serif;">'+ cEOL
	cFile += '		<h1 style="font:normal normal normal 22px '+"'open sans'"+', sans-serif; color:rgb(0, 136, 203);padding-top: 	3px;padding-bottom:	3px;">'+ cEOL
	cFile += '			Pedido de Compra '+ cEOL
	cFile += '		</h1>'+ cEOL
	cFile += '		<h2 style="font:normal normal normal 14px '+"'open sans'"+', sans-serif;">%cContato%</h2>' + cEOL
	cFile += '		<h2 style="font:normal normal normal 14px '+"'open sans'"+', sans-serif;">O Pedido de Compra n&uacute;mero %cPedCom% acaba de ser %cOpera%.</h2>'+ cEOL
	cFile += '		<h2 style="font:normal normal normal 14px '+"'open sans'"+', sans-serif;">Solicitamos que os itens discriminados abaixo sejam %cMsgMail%.<h2>'+ cEOL
	
	cFile += '		<!-- Cabeçalho do Pedido --> '+ cEOL
	cFile += '		<div class="grid" style="border-top:solid rgb(0, 136, 203) 2px; padding-top:10px;padding-bottom:5px;margin-top:10px;">'+ cEOL
	cFile += '			<table style="width:450px;font:normal normal normal 14px '+"'open sans'"+', sans-serif;text-align:leftborder-width:0px;">'+ cEOL
	cFile += '				<tr>'+ cEOL
	cFile += '					<td>Pedido de Compra</td> '+ cEOL
	cFile += '					<td>%cPedCom%</td>'+ cEOL
	cFile += '				</tr>'+ cEOL
	cFile += '				<tr>'+ cEOL
	cFile += '					<td>Fornecedor/Loja</td> '+ cEOL
	cFile += '					<td>%cFornLoja%</td>'+ cEOL
	cFile += '				</tr>'+ cEOL
	cFile += '				<tr>'+ cEOL
	cFile += '					<td>Cliente</td> '+ cEOL
	cFile += '					<td>%cCliente%</td>'+ cEOL
	cFile += '				</tr>'+ cEOL
	cFile += "			</table>"+ cEOL
	cFile += '		</div>'+ cEOL
		
	cFile += '		<!-- Itens do Pedido -->'+ cEOL
	cFile += '		<div class="grid" style="border-top:solid rgb(0, 136, 203) 2px; padding-top:10px;padding-bottom:5px;margin-top:10px;">'+ cEOL
	cFile += '			<table style="width:450px;font:normal normal normal 14px '+"'open sans'"+', sans-serif;text-align:leftborder-width:0px;">'+ cEOL
	cFile += '				<thead style="font:normal normal normal 14px '+"'open sans'"+', sans-serif;background:Gray;color:White;text-align:left;border-width:0px;">'+ cEOL
	cFile += '					<tr>'+ cEOL
	cFile += '						<td style="width:150px;">Item</td>'+ cEOL
	cFile += '						<td style="width:150px;">Produto</td>'+ cEOL
	cFile += '						<td style="width:400px;">Descri&ccedil;&atilde;o</td>'+ cEOL
	cFile += '						<td style="width:150px;">UM</td>'+ cEOL
	cFile += '						<td style="width:150px;">Quantidade</td>'+ cEOL
	cFile += '						<td style="width:150px;">Vl. Unit</td>'+ cEOL
	cFile += '						<td style="width:150px;">Total</td>'+ cEOL
	cFile += '						<td style="width:150px;">Dt. Entrega</td>'+ cEOL
	cFile += '					</tr>'+ cEOL
	cFile += '				</thead>'+ cEOL
	cFile += '				<tbody>'+ cEOL
	cFile += '					<tr>'+ cEOL
	cFile += '						<td style="width:150px;">%It.cItem%</td>'+ cEOL
	cFile += '						<td style="width:150px;">%It.cCod%</td>'+ cEOL
	cFile += '						<td style="width:400px;">%It.cDesc%</td>'+ cEOL
	cFile += '						<td style="width:150px;">%It.cUM%</td>'+ cEOL
	cFile += '						<td style="width:150px;">%It.nQuant%</td>'+ cEOL
	cFile += '						<td style="width:150px;">%It.nVlUnit%</td>'+ cEOL
	cFile += '						<td style="width:150px;">%It.nTotal%</td>'+ cEOL
	cFile += '						<td style="width:150px;">%It.dDtEntrega%</td>'+ cEOL
	cFile += '					</tr>'+ cEOL
	cFile += '				</tbody>'+ cEOL
	cFile += '			</table>'+ cEOL
	cFile += "		</div>"+ cEOL
	cFile += '	</div>'+ cEOL
	cFile += '	</body>'+ cEOL
	cFile += "</html>"+ cEOL

	// Grava o arquivo no diretório esperado
	oFile := FWFileWriter():New( cFileWF, .F. )
	if oFile:Create()
		oFile:Write( cFile )
		oFile:Close()
	endif

	lSuccess := File( cFileWF )
return lSuccess

/*/{Protheus.doc} closeVld
Função de validação para fechamento da tela do Painel de Compras.
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 11/22/2024
@return logical, lClose
/*/
static function closeVld()
	local lClose  := .T. as logical
	local nChoice := 0 as numeric
	lClose := len( aCarCom ) == 0
	if ! lClose
		nChoice := Aviso( 'A T E N Ç Ã O !', 'Seu carrinho não está vazio, você poderá "Descartar" os itens do '+;
					'carrinho ou "Continuar mais tarde..." para dar continuidade no processo de compra. O quê deseja fazer?',;
					{ 'Descartar carrinho','Continuar mais tarde', 'Ficar na rotina' }, 3  )
		lClose := nChoice == 1 .or. nChoice == 2
		if nChoice == 1
			fErase( U_JSPATHSV() )
			FreeObj( oRestore)
			oRestore := Nil
		endif
	endif
return lClose

/*/{Protheus.doc} procCar
Função responsável pela realização do processamento dos carrinhos de compra pendentes
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 11/22/2024
/*/
static function procCar()
	
	local aArea   := FORTMP->( GetArea() )
	local aForLoj := {} as array
	local nX      := 0  as numeric
	
	if len( aCarCom ) > 0
		for nX := 1 to len( aCarCom )
			if aScan( aForLoj, {|x| x[1] + x[2] == aCarCom[nX][carPos('C7_FORNECE')] + aCarCom[nX][carPos('C7_LOJA')] } ) == 0
				aAdd( aForLoj, { aCarCom[nX][carPos('C7_FORNECE')], aCarCom[nX][carPos('C7_LOJA')] } )
			endif
		next nX
	endif

	if len( aForLoj ) > 0
		for nX := 1 to len( aForLoj )
			fCarCom( aForLoj[nX][1], aForLoj[nX][2] )
		next nX
	endif

	restArea( aArea )
return Nil

/*/{Protheus.doc} sortCol
Função para ordenar grid conforme coluna que for clicada
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 11/22/2024
@param oBrw, object, Objeto do Browse
/*/
static function sortCol( oBrw, aData, nCol )

	default aData := aColPro
	// nCol: posição do dado da coluna clicada no vetor da grid, informada por cada coluna em JSCOLPRO.
	// oBrw:ColPos() devolve a coluna da célula em foco (não a do cabeçalho clicado) e fica só como fallback
	default nCol  := oBrw:ColPos()

	// Clique repetido na mesma coluna inverte o sentido; numa nova coluna, começa em ordem crescente
	if nLastCol == nCol
		lCrescente := ! lCrescente
	else
		lCrescente := .T.
	endif

	nLastCol := nCol
	aplSort( aData )
	oBrw:UpdateBrowse()
return Nil

/*/{Protheus.doc} aplSort
Aplica a ordenação escolhida pelo usuário no cabeçalho da grid (coluna nLastCol e sentido lCrescente).
Também é chamada após cada filtro/recarga (chgFilter), para a ordenação não se perder
@type function
@version 23.0018
@author Jean Carlos Pandolfo Saggin
@since 14/10/2026
@param aData, array, vetor de dados da grid (ordenado por referência)
/*/
static function aplSort( aData )
	if nLastCol > 0 .and. len( aData ) > 0 .and. nLastCol <= len( aData[1] )
		aSort( aData,,, {|x,y| cmpLin( x, y ) } )
	endif
return Nil

/*/{Protheus.doc} cmpLin
Compara duas linhas da grid para a ordenação: chave principal na coluna escolhida (no sentido escolhido) e
desempate, sempre crescente, pela descrição e depois pelo código do produto (aSort não é estável)
@type function
@version 23.0018
@author Jean Carlos Pandolfo Saggin
@since 14/10/2026
@param x, array, primeira linha
@param y, array, segunda linha
@return logical, lAntes - .T. quando x deve vir antes de y
/*/
static function cmpLin( x, y )

	local nRet := cmpVal( x[nLastCol], y[nLastCol] ) as numeric

	if ! lCrescente
		nRet := -nRet
	endif
	if nRet == 0 .and. nPosDes > 0
		nRet := cmpVal( x[nPosDes], y[nPosDes] )
	endif
	if nRet == 0 .and. nPosPrd > 0
		nRet := cmpVal( x[nPosPrd], y[nPosPrd] )
	endif

return nRet < 0

/*/{Protheus.doc} cmpVal
Compara dois valores de uma mesma coluna, tolerando tipos diferentes (Nil, lógico ou mistura de tipos)
@type function
@version 23.0018
@author Jean Carlos Pandolfo Saggin
@since 14/10/2026
@param xA, variant, primeiro valor
@param xB, variant, segundo valor
@return numeric, nRet - -1 (xA antes), 0 (iguais) ou 1 (xA depois)
/*/
static function cmpVal( xA, xB )

	local nRet := 0 as numeric

	// Lógicos não suportam comparação por < e >: .F. vem antes de .T.
	if ValType( xA ) == 'L'
		if xA
			xA := 1
		else
			xA := 0
		endif
	endif
	if ValType( xB ) == 'L'
		if xB
			xB := 1
		else
			xB := 0
		endif
	endif
	if ValType( xA ) != ValType( xB )
		xA := cValToChar( xA )
		xB := cValToChar( xB )
	endif

	if xA == xB
		nRet := 0
	elseif xA < xB
		nRet := -1
	else
		nRet := 1
	endif

return nRet

/*/{Protheus.doc} grvMinMax
Grava a alteração de estoque mínimo/máximo feita na grid seguindo a mesma regra da leitura (U_JSQRYINF): em cada
filial de destino, grava no indicador de produto (SBZ) quando o ambiente usa indicador e existe registro do produto
para a filial; sem registro (ou sem indicador), grava no cadastro geral do produto (SB1). Com mais de uma filial
selecionada, a coluna exibe o total consolidado das filiais (mmSomaOri) e o usuário escolhe se a alteração vale só para a filial atual ou para
todas as filiais selecionadas (mmFilDst); se a gravação também for alterar filiais fora da escolha (tabela
compartilhada, como o SB1 de um produto sem indicador na filial), avisa quais são e pede confirmação (mmConfExt). Ao
final, a coluna é recalculada com os valores gravados em cada filial. Cancelando qualquer uma das mensagens, a célula
volta ao valor de antes da edição (guardado em U_PCOMPRE) e a edição é encerrada, sem gravar nada
@type function
@version 27.0006
@author Jean Carlos Pandolfo Saggin
@since 14/10/2026
@param cField, character, campo editado (B1_EMIN ou B1_EMAX)
@param cProd, character, código do produto
@param nValue, numeric, novo valor
@param lReturn, logical, (referência) retorno da validação da edição
@return logical, lTratado - .T.: a alteração é sempre tratada aqui (gravada na SBZ/SB1 ou cancelada pelo usuário, com o
valor anterior devolvido à célula)
/*/
static function grvMinMax( cField, cProd, nValue, lReturn )

	local lTratado := .T. as logical
	local lUsaInd  := mmUsaInd() as logical
	local lGrava   := .T. as logical
	local cCpoBZ   := 'BZ_'+ SubStr( cField, 4 ) as character	// B1_EMIN -> BZ_EMIN | B1_EMAX -> BZ_EMAX
	local cFilBkp  := cFilAnt as character
	local nPosFul  := aScan( aFullPro, {|x| x[nPosPrd] == cProd } ) as numeric
	local aFilDst  := {} as array
	local aPlano   := {} as array
	local nX       := 0 as numeric

	// Filiais em que a alteração será gravada: com mais de uma filial selecionada, o usuário escolhe
	if len( _aFil ) > 1
		aFilDst := mmFilDst( cField, cProd )
	else
		aFilDst := { _aFil[1] }
	endif

	if len( aFilDst ) > 0
		// Onde gravar em cada filial de destino (SBZ ou SB1), uma única vez por tabela compartilhada
		aPlano := mmPlano( cProd, aFilDst, lUsaInd )
		// Filiais escolhidas pelo usuário (mais de uma filial selecionada): se a gravação também alterar filiais fora da
		// escolha (ex.: produto sem indicador na filial e cadastro do produto compartilhado), avisa e pede confirmação
		if len( _aFil ) > 1
			lGrava := mmConfExt( cField, cProd, aFilDst, aPlano, lUsaInd )
		endif
	else
		lGrava := .F.
	endif

	if ! lGrava
		// Cancelado pelo usuário: devolve à célula o valor de antes da edição (guardado em U_PCOMPRE) e encerra a edição
		// normalmente (retorno .T.), para o cursor sair da célula em vez de ficar preso nela. Sem o valor guardado para
		// este produto/campo, usa o valor carregado na grid (vetor de backup)
		if len( _aMMAnt ) == 3 .and. _aMMAnt[1] == cProd .and. _aMMAnt[2] == cField
			aColPro[oBrwPro:nAt][gtMain(cField)] := _aMMAnt[3]
		elseif nPosFul > 0
			aColPro[oBrwPro:nAt][gtMain(cField)] := aFullPro[nPosFul][gtMain(cField)]
		endif
		lReturn := .T.
	else
		for nX := 1 to len( aPlano )
			cFilAnt := aPlano[nX][2]
			if aPlano[nX][3]
				DBSelectArea( 'SBZ' )
				SBZ->( DBSetOrder( 1 ) )		// BZ_FILIAL + BZ_COD
				if SBZ->( DBSeek( FWxFilial( 'SBZ' ) + cProd ) ) .and. SBZ->( FieldGet( FieldPos( cCpoBZ ) ) ) != nValue
					RecLock( 'SBZ', .F. )
					SBZ->( FieldPut( FieldPos( cCpoBZ ), nValue ) )
					SBZ->( MsUnlock() )
				endif
			else
				mmGrvSB1( cField, cProd, nValue )
			endif
			cFilAnt := cFilBkp
		next nX

		// Coluna da grid e vetor por filial com os valores efetivamente gravados (soma das filiais selecionadas)
		mmAtuGrd( cField, cProd, lUsaInd )
	endif
	// Valor de antes da edição vale só para esta edição
	_aMMAnt := {}

return lTratado

/*/{Protheus.doc} mmPlano
Monta o plano de gravação do estoque mínimo/máximo: para cada filial de destino, a tabela onde o valor deve ser
gravado (mmChave), com uma única entrada por registro compartilhado entre as filiais de destino
@type function
@version 27.0003
@author Jean Carlos Pandolfo Saggin
@since 11/11/2026
@param cProd, character, código do produto
@param aFilDst, array, filiais de destino
@param lUsaInd, logical, .T. quando o ambiente utiliza indicador de produto (mmUsaInd)
@return array, aPlano - por entrada: { chave (mmChave), filial a posicionar para gravar, .T. = SBZ / .F. = SB1, filiais de destino atendidas }
/*/
static function mmPlano( cProd, aFilDst, lUsaInd )

	local aPlano  := {} as array
	local cFilBkp := cFilAnt as character
	local cChave  := "" as character
	local cFilGrv := "" as character
	local lSBZ    := .F. as logical
	local nPos    := 0 as numeric
	local nX      := 0 as numeric

	for nX := 1 to len( aFilDst )
		cChave := mmChave( aFilDst[nX], cProd, lUsaInd )
		lSBZ   := Left( cChave, 3 ) == 'SBZ'
		// SBZ: grava a partir da filial de destino. SB1 compartilhado com a filial logada: grava a partir dela (como nas
		// demais colunas da grid); SB1 exclusivo: a partir da filial de destino
		cFilGrv := aFilDst[nX]
		if ! lSBZ .and. 'SB1'+ FWxFilial( 'SB1' ) == cChave
			cFilGrv := cFilBkp
		endif
		nPos := aScan( aPlano, {|x| x[1] == cChave } )
		if nPos == 0
			aAdd( aPlano, { cChave, cFilGrv, lSBZ, { aFilDst[nX] } } )
		else
			aAdd( aPlano[nPos][4], aFilDst[nX] )
		endif
	next nX

return aPlano

/*/{Protheus.doc} mmChave
Tabela de onde a filial lê o estoque mínimo/máximo do produto (mesma regra de U_JSQRYINF): indicador de produto
(SBZ) da filial quando ela usa indicador (MV_ARQPROD = SBZ) e existe registro do produto, senão cadastro geral do
produto (SB1).
A chave leva a filial da tabela (xFilial), o que identifica as filiais que compartilham o mesmo registro
@type function
@version 27.0003
@author Jean Carlos Pandolfo Saggin
@since 11/11/2026
@param cFil, character, filial
@param cProd, character, código do produto
@param lUsaInd, logical, .T. quando o ambiente utiliza indicador de produto (mmUsaInd)
@return character, cChave - 'SBZ' + filial da SBZ ou 'SB1' + filial do SB1
/*/
static function mmChave( cFil, cProd, lUsaInd )

	local cChave  := "" as character
	local cFilBkp := cFilAnt as character

	cFilAnt := cFil
	// Indicador de produto somente com o parâmetro MV_ARQPROD = SBZ na filial
	if lUsaInd .and. U_JSUSASBZ()
		DBSelectArea( 'SBZ' )
		SBZ->( DBSetOrder( 1 ) )		// BZ_FILIAL + BZ_COD
		if SBZ->( DBSeek( FWxFilial( 'SBZ' ) + cProd ) )
			cChave := 'SBZ'+ FWxFilial( 'SBZ' )
		endif
	endif
	if Empty( cChave )
		cChave := 'SB1'+ FWxFilial( 'SB1' )
	endif
	cFilAnt := cFilBkp

return cChave

/*/{Protheus.doc} mmConfExt
Com as filiais de destino escolhidas pelo usuário (mais de uma filial selecionada), verifica se a gravação do estoque
mínimo/máximo também vai alterar filiais da empresa fora da escolha: a filial de destino sem indicador de produto
(SBZ) grava no cadastro do produto (SB1) que, compartilhado, vale para todas as filiais sem indicador próprio. Nesse
caso, avisa quais filiais também serão alteradas e pede confirmação antes de gravar
@type function
@version 27.0003
@author Jean Carlos Pandolfo Saggin
@since 11/11/2026
@param cField, character, campo editado (B1_EMIN ou B1_EMAX)
@param cProd, character, código do produto
@param aFilDst, array, filiais de destino escolhidas pelo usuário
@param aPlano, array, plano de gravação (mmPlano)
@param lUsaInd, logical, .T. quando o ambiente utiliza indicador de produto (mmUsaInd)
@return logical, lGrava - .T. quando nenhuma outra filial é afetada ou o usuário confirmou a gravação
/*/
static function mmConfExt( cField, cProd, aFilDst, aPlano, lUsaInd )

	local lGrava := .T. as logical
	local cMsg   := mmExtMsg( cField, cProd, aFilDst, aPlano, lUsaInd ) as character

	if ! Empty( cMsg )
		if ssWebOn()
			lGrava := _lMMCont		// Nova interface: confirmação feita na página antes da gravação
		else
			lGrava := Aviso( 'Alteração em outras filiais', cMsg, { 'Continuar', 'Cancelar' }, 3 ) == 1
		endif
	endif

return lGrava

/*/{Protheus.doc} mmExtMsg
Com as filiais de destino escolhidas pelo usuário (mais de uma filial selecionada), monta o aviso de que a gravação
do estoque mínimo/máximo também vai alterar filiais da empresa fora da escolha: a filial de destino sem indicador de
produto (SBZ) grava no cadastro do produto (SB1) que, compartilhado, vale para todas as filiais sem indicador próprio.
Usada pela confirmação da interface clássica (mmConfExt) e pela nova interface, que pergunta na página
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param cField, character, campo editado (B1_EMIN ou B1_EMAX)
@param cProd, character, código do produto
@param aFilDst, array, filiais de destino escolhidas pelo usuário
@param aPlano, array, plano de gravação (mmPlano)
@param lUsaInd, logical, .T. quando o ambiente utiliza indicador de produto (mmUsaInd)
@return character, cMsg - aviso (vazio quando nenhuma outra filial é afetada)
/*/
static function mmExtMsg( cField, cProd, aFilDst, aPlano, lUsaInd )

	local aFilEmp := getFilData( {} ) as array
	local cTitCpo := AllTrim( aHeaPro[gtMain(cField)-2][1] ) as character
	local cFilEmp := "" as character
	local cChave  := "" as character
	local cDstB1  := "" as character
	local cExtB1  := "" as character
	local cExtBZ  := "" as character
	local cMsg    := "" as character
	local cNaFil  := "na filial " as character
	local cSoFil  := "somente a filial escolhida, cadastre antes o indicador do produto (SBZ) nessa filial." as character
	local lArqBZ  := lUsaInd .and. U_JSUSASBZ() as logical	// Indicador de produto em uso (parâmetro MV_ARQPROD = SBZ)
	local nDstB1  := 0 as numeric
	local nPos    := 0 as numeric
	local nX      := 0 as numeric
	local nY      := 0 as numeric

	// Filiais de destino sem indicador próprio do produto (gravação no cadastro do produto)
	for nX := 1 to len( aPlano )
		if ! aPlano[nX][3]
			for nY := 1 to len( aPlano[nX][4] )
				if ! Empty( cDstB1 )
					cDstB1 += ', '
				endif
				cDstB1 += AllTrim( aPlano[nX][4][nY] )
				nDstB1++
			next nY
		endif
	next nX

	// Demais filiais da empresa que leem o valor de um dos registros que serão gravados
	for nX := 1 to len( aFilEmp )
		cFilEmp := PadR( aFilEmp[nX][2], len( cFilAnt ) )
		if aScan( aFilDst, {|x| AllTrim( x ) == AllTrim( cFilEmp ) } ) == 0
			cChave := mmChave( cFilEmp, cProd, lUsaInd )
			nPos   := aScan( aPlano, {|x| x[1] == cChave } )
			if nPos > 0
				if aPlano[nPos][3]
					if ! Empty( cExtBZ )
						cExtBZ += ', '
					endif
					cExtBZ += aFilEmp[nX][2] +' - '+ aFilEmp[nX][3]
				else
					if ! Empty( cExtB1 )
						cExtB1 += ', '
					endif
					cExtB1 += aFilEmp[nX][2] +' - '+ aFilEmp[nX][3]
				endif
			endif
		endif
	next nX

	if nDstB1 > 1
		cNaFil := "nas filiais "
		cSoFil := "somente as filiais escolhidas, cadastre antes o indicador do produto (SBZ) nessas filiais."
	endif

	if ! Empty( cExtB1 ) .or. ! Empty( cExtBZ )
		cMsg := 'A alteração de '+ cTitCpo +' do produto '+ AllTrim( cProd ) +' - '+ AllTrim( aColPro[oBrwPro:nAt][nPosDes] ) +;
				' não vai ficar restrita à escolha feita.'+ CEOL
		if ! Empty( cExtB1 )
			cMsg += CEOL
			if lArqBZ
				cMsg += 'O produto não tem indicador de produto (SBZ) '+ cNaFil + cDstB1 +', então o valor será gravado no cadastro do produto (SB1), '+;
						'que é compartilhado. A alteração também vai valer para estas filiais, que não têm indicador próprio do produto: '+ cExtB1 +'.'+ CEOL + CEOL
				cMsg += 'Para alterar '+ cSoFil + CEOL
			else
				cMsg += 'O ambiente não utiliza indicador de produto (parâmetro MV_ARQPROD diferente de SBZ), então o valor será gravado no cadastro do produto (SB1), '+;
						'que é compartilhado. A alteração também vai valer para estas filiais: '+ cExtB1 +'.'+ CEOL
			endif
		endif
		if ! Empty( cExtBZ )
			cMsg += CEOL +'O indicador de produto (SBZ) é compartilhado entre filiais. A alteração também vai valer para estas filiais: '+ cExtBZ +'.'+ CEOL
		endif
		cMsg += CEOL +'Deseja continuar?'
	endif

return cMsg

/*/{Protheus.doc} mmFilDst
Pergunta ao usuário, quando há mais de uma filial selecionada, em quais filiais a alteração de estoque mínimo/máximo
feita na grid deve ser gravada: somente na filial atual (logada) ou em todas as filiais selecionadas no filtro
@type function
@version 27.0003
@author Jean Carlos Pandolfo Saggin
@since 11/11/2026
@param cField, character, campo editado (B1_EMIN ou B1_EMAX)
@param cProd, character, código do produto
@return array, aFilDst - filiais de destino (vazio quando o usuário cancela)
/*/
static function mmFilDst( cField, cProd )

	local aFilDst := {} as array
	local cTitCpo := AllTrim( aHeaPro[gtMain(cField)-2][1] ) as character
	local cSelec  := "" as character
	local cMsg    := "" as character
	local nOpc    := 0 as numeric
	local nX      := 0 as numeric

	for nX := 1 to len( _aFil )
		if nX > 1
			cSelec += ', '
		endif
		cSelec += AllTrim( _aFil[nX] )
	next nX

	cMsg := 'Você está tentando editar '+ cTitCpo +' para o produto '+ AllTrim( cProd ) +' - '+ AllTrim( aColPro[oBrwPro:nAt][nPosDes] ) +;
			' com mais do que uma filial selecionada. Para qual filial gostaria de aplicar a alteração?'+ CEOL + CEOL
	cMsg += 'Filial Atual: '+ AllTrim( cFilAnt ) +' - '+ fName( cFilAnt ) + CEOL
	cMsg += 'Filiais Selecionadas: '+ cSelec + CEOL + CEOL
	cMsg += 'O valor informado será gravado em cada filial escolhida. Com mais de uma filial selecionada, a coluna soma o indicador de cada filial; '+;
			'o cadastro do produto, quando compartilhado pelas filiais sem indicador, conta uma vez só.'
	if aScan( _aFil, {|x| x == cFilAnt } ) == 0
		cMsg += CEOL +'A filial atual não está entre as filiais selecionadas: o total exibido na grid só muda se a alteração também valer para alguma delas.'
	endif

	if ssWebOn()
		nOpc := _nMMOpc		// Nova interface: escolha feita na página antes da gravação
	else
		nOpc := Aviso( 'Mais de uma filial selecionada', cMsg, { 'Filial Atual', 'Filiais Selecionadas', 'Cancelar' }, 3 )
	endif
	if nOpc == 1
		aFilDst := { cFilAnt }
	elseif nOpc == 2
		aFilDst := aClone( _aFil )
	endif

return aFilDst

/*/{Protheus.doc} mmUsaInd
Indica se a estrutura do indicador de produto (SBZ) para o estoque mínimo/máximo está no dicionário de dados (tabela
com os campos BZ_EMIN e BZ_EMAX). O uso em cada filial depende ainda do parâmetro MV_ARQPROD = SBZ (U_JSUSASBZ,
avaliado em mmChave, mmValFil e mmMapOri): usando, o indicador vale para as filiais que têm registro do produto na
SBZ; as demais filiais usam o cadastro geral do produto (SB1), a mesma regra da leitura (U_JSQRYINF)
@type function
@version 27.0005
@author Jean Carlos Pandolfo Saggin
@since 11/11/2026
@return logical, lUsaInd
/*/
static function mmUsaInd()

	local lUsaInd := .F. as logical

	if FWAliasInDic( 'SBZ' )
		DBSelectArea( 'SBZ' )
		lUsaInd := SBZ->( FieldPos( 'BZ_EMIN' ) ) > 0 .and. SBZ->( FieldPos( 'BZ_EMAX' ) ) > 0
	endif

return lUsaInd

/*/{Protheus.doc} mmGrvSB1
Grava o estoque mínimo/máximo no cadastro geral do produto (SB1) da filial corrente pela rotina padrão (MATA010),
somente quando o valor gravado é diferente do novo valor. Falhas da rotina padrão são exibidas ao usuário
@type function
@version 27.0003
@author Jean Carlos Pandolfo Saggin
@since 11/11/2026
@param cField, character, campo editado (B1_EMIN ou B1_EMAX)
@param cProd, character, código do produto
@param nValue, numeric, novo valor
@return logical, lOk - .F. quando a rotina padrão recusou a alteração
/*/
static function mmGrvSB1( cField, cProd, nValue )

	local lOk     := .T. as logical
	local aVetPrd := {} as array

	Private lMsErroAuto := .F.

	DBSelectArea( 'SB1' )
	SB1->( DBSetOrder( 1 ) )		// B1_FILIAL + B1_COD
	if SB1->( DBSeek( FWxFilial( 'SB1' ) + cProd ) ) .and. SB1->( FieldGet( FieldPos( cField ) ) ) != nValue
		aAdd( aVetPrd, { "B1_FILIAL", FWxFilial( 'SB1' ), Nil } )
		aAdd( aVetPrd, { "B1_COD"   , cProd, Nil } )
		aAdd( aVetPrd, { cField     , nValue, Nil } )
		MSExecAuto( {|x, y| Mata010( x, y ) }, aVetPrd, 4 )
		if lMsErroAuto
			lOk := .F.
			MostraErro()
		endif
	endif

return lOk

/*/{Protheus.doc} mmAtuGrd
Atualiza o estoque mínimo/máximo do produto no vetor por filial (_aProdFil) com o valor efetivamente gravado em cada
filial selecionada e devolve à coluna da grid o total consolidado: cada registro de origem entra uma única vez na
soma - o indicador (SBZ) de cada filial é somado; o cadastro do produto (SB1) compartilhado pelas filiais sem
indicador conta uma vez só (mesma regra da carga da grid). Relê o banco porque uma tabela compartilhada pode ter
alterado o valor de outras filiais além das escolhidas, e porque uma gravação recusada mantém o valor anterior
@type function
@version 27.0004
@author Jean Carlos Pandolfo Saggin
@since 11/11/2026
@param cField, character, campo editado (B1_EMIN ou B1_EMAX)
@param cProd, character, código do produto
@param lUsaInd, logical, .T. quando o ambiente utiliza indicador de produto (mmUsaInd)
/*/
static function mmAtuGrd( cField, cProd, lUsaInd )

	local nCol    := gtMain( cField ) as numeric
	local nPosFul := aScan( aFullPro, {|x| x[nPosPrd] == cProd } ) as numeric
	local aIdx    := idxProd( cProd ) as array
	local aOrig   := {} as array
	local cFil    := "" as character
	local cOri    := "" as character
	local nSoma   := 0 as numeric
	local nX      := 0 as numeric

	if len( aIdx ) > 0
		for nX := 1 to len( aIdx )
			cFil := _aProdFil[aIdx[nX]][len(_aProdFil[aIdx[nX]])]
			_aProdFil[aIdx[nX]][nCol] := mmValFil( cFil, cField, cProd, lUsaInd )
			// Cada registro de origem (indicador da filial ou cadastro do produto) entra uma única vez na soma
			cOri := mmChave( cFil, cProd, lUsaInd )
			if aScan( aOrig, {|x| x == cOri } ) == 0
				aAdd( aOrig, cOri )
				nSoma += _aProdFil[aIdx[nX]][nCol]
			endif
		next nX
		aColPro[oBrwPro:nAt][nCol] := nSoma
	endif
	if nPosFul > 0
		aFullPro[nPosFul] := aClone( aColPro[oBrwPro:nAt] )
	endif

return Nil

/*/{Protheus.doc} mmValFil
Estoque mínimo/máximo gravado para o produto numa filial: indicador de produto (SBZ) da filial quando ela usa
indicador (MV_ARQPROD = SBZ) e existe registro; senão, o cadastro geral do produto (SB1) - mesma regra de U_JSQRYINF
@type function
@version 27.0003
@author Jean Carlos Pandolfo Saggin
@since 11/11/2026
@param cFil, character, filial
@param cField, character, campo (B1_EMIN ou B1_EMAX)
@param cProd, character, código do produto
@param lUsaInd, logical, .T. quando o ambiente utiliza indicador de produto (mmUsaInd)
@return numeric, nValor
/*/
static function mmValFil( cFil, cField, cProd, lUsaInd )

	local nValor  := 0 as numeric
	local cFilBkp := cFilAnt as character
	local lAchou  := .F. as logical

	cFilAnt := cFil
	// Indicador de produto somente com o parâmetro MV_ARQPROD = SBZ na filial
	if lUsaInd .and. U_JSUSASBZ()
		DBSelectArea( 'SBZ' )
		SBZ->( DBSetOrder( 1 ) )		// BZ_FILIAL + BZ_COD
		lAchou := SBZ->( DBSeek( FWxFilial( 'SBZ' ) + cProd ) )
		if lAchou
			nValor := SBZ->( FieldGet( FieldPos( 'BZ_'+ SubStr( cField, 4 ) ) ) )
		endif
	endif
	if ! lAchou
		DBSelectArea( 'SB1' )
		SB1->( DBSetOrder( 1 ) )		// B1_FILIAL + B1_COD
		if SB1->( DBSeek( FWxFilial( 'SB1' ) + cProd ) )
			nValor := SB1->( FieldGet( FieldPos( cField ) ) )
		endif
	endif
	cFilAnt := cFilBkp

return nValor

/*/{Protheus.doc} mmMapOri
Monta, a cada carga da grid com mais de uma filial selecionada, o mapa de origem do estoque mínimo/máximo usado na
consolidação das filiais (mmOrigem): para cada filial selecionada, se ela usa indicador de produto (MV_ARQPROD = SBZ)
e a filial da SBZ e do SB1 (xFilial); e, numa única consulta, os produtos com indicador (SBZ) cadastrado nessas filiais
@type function
@version 27.0005
@author Jean Carlos Pandolfo Saggin
@since 16/11/2026
/*/
static function mmMapOri()

	local lUsaInd := mmUsaInd() as logical
	local lArqBZ  := .F. as logical
	local cFilBkp := cFilAnt as character
	local cXFilBZ := "" as character
	local cInFil  := "" as character
	local cQuery  := "" as character
	local cAlias  := "" as character
	local aFilBZ  := {} as array
	local nX      := 0 as numeric

	hOriMM := HMNew()
	for nX := 1 to len( _aFil )
		cFilAnt := _aFil[nX]
		cXFilBZ := ""
		// Indicador de produto somente com o parâmetro MV_ARQPROD = SBZ na filial
		lArqBZ  := lUsaInd .and. U_JSUSASBZ()
		if lArqBZ
			cXFilBZ := FWxFilial( 'SBZ' )
			if aScan( aFilBZ, {|x| x == cXFilBZ } ) == 0
				aAdd( aFilBZ, cXFilBZ )
			endif
		endif
		HMSet( hOriMM, '#'+ AllTrim( _aFil[nX] ), { lArqBZ, cXFilBZ, FWxFilial( 'SB1' ) } )
	next nX
	cFilAnt := cFilBkp

	if len( aFilBZ ) > 0
		for nX := 1 to len( aFilBZ )
			if nX > 1
				cInFil += ","
			endif
			cInFil += "'"+ aFilBZ[nX] +"'"
		next nX
		cQuery := "SELECT BZ.BZ_FILIAL, BZ.BZ_COD FROM "+ RetSqlName( 'SBZ' ) +" BZ "
		cQuery += "WHERE BZ.BZ_FILIAL IN ( "+ cInFil +" ) "
		cQuery += "  AND BZ.D_E_L_E_T_ = ' ' "
		cAlias := MPSysOpenQuery( cQuery )
		while ! ( cAlias )->( EOF() )
			HMSet( hOriMM, AllTrim( ( cAlias )->BZ_FILIAL ) +'|'+ AllTrim( ( cAlias )->BZ_COD ), .T. )
			( cAlias )->( DBSkip() )
		end
		( cAlias )->( DBCloseArea() )
	endif

return Nil

/*/{Protheus.doc} mmOrigem
Registro de onde a filial lê o estoque mínimo/máximo do produto, no mesmo formato de mmChave ('SBZ' ou 'SB1' seguido
da filial da tabela): filiais que leem o mesmo registro têm a mesma origem e entram uma única vez na soma das filiais.
Usa o mapa da carga (mmMapOri); sem o mapa para a filial, consulta o banco (mmChave)
@type function
@version 27.0004
@author Jean Carlos Pandolfo Saggin
@since 16/11/2026
@param cProd, character, código do produto
@param cFil, character, filial
@return character, cOrigem
/*/
static function mmOrigem( cProd, cFil )

	local cOrigem := "" as character
	local aXFil   := {} as array
	local lTemBZ  := .F. as logical

	if ValType( hOriMM ) == 'O' .and. HMGet( hOriMM, '#'+ AllTrim( cFil ), @aXFil )
		if aXFil[1] .and. HMGet( hOriMM, AllTrim( aXFil[2] ) +'|'+ AllTrim( cProd ), @lTemBZ )
			cOrigem := 'SBZ'+ aXFil[2]
		else
			cOrigem := 'SB1'+ aXFil[3]
		endif
	else
		cOrigem := mmChave( cFil, cProd, mmUsaInd() )
	endif

return cOrigem

/*/{Protheus.doc} mmSomaOri
Total consolidado do estoque mínimo/máximo de um produto entre as filiais selecionadas: soma o valor de cada filial
contando cada registro de origem uma única vez - o indicador (SBZ) de cada filial é somado; o cadastro do produto (SB1)
compartilhado pelas filiais sem indicador conta uma vez só. Mesma regra da coluna da grid (fLoadInf e mmAtuGrd)
@type function
@version 27.0004
@author Jean Carlos Pandolfo Saggin
@since 16/11/2026
@param aIdx, array, posições do produto em _aProdFil
@param nCol, numeric, coluna do estoque mínimo ou máximo
@return numeric, nSoma
/*/
static function mmSomaOri( aIdx, nCol )

	local aOrig := {} as array
	local cOri  := "" as character
	local nSoma := 0 as numeric
	local nX    := 0 as numeric

	if len( aIdx ) == 1
		nSoma := _aProdFil[aIdx[1]][nCol]
	else
		for nX := 1 to len( aIdx )
			cOri := mmOrigem( _aProdFil[aIdx[nX]][nPosPrd], _aProdFil[aIdx[nX]][len(_aProdFil[aIdx[nX]])] )
			if aScan( aOrig, {|x| x == cOri } ) == 0
				aAdd( aOrig, cOri )
				nSoma += _aProdFil[aIdx[nX]][nCol]
			endif
		next nX
	endif

return nSoma

/*/{Protheus.doc} PCOMPRE
Função de pré-validação para edição de colunas do browse
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 11/24/2024
@param oBrw, object, objeto do browse
@param oCol, object, objeto da coluna clicada
@param cPre, character, character onde o click foi realizado
@return logical, lCanEdit
/*/
user function PCOMPRE(oBrw, oCol, cPre )
	
	local lCanEdit := .T. as logical
	local oQtdFil         as object
	local nAux     := 0 as numeric
	local bOk      := {|| nAux := 0, aEval( _aProdFil, {|x| iif( x[nPosPrd] == cProduto, nAux+= x[nPosNec], nil ) } ),;
						  aColPro[aScan(aColPro, {|x| x[nPosPrd] == cProduto })][nPosNec] := nAux,;
						  updCarCom( cProduto ),;
						  oBrwPro:LineRefresh(),;
						  oQtdFil:End() }

	local bCancel  :={|| oQtdFil:End() }
	local aButtons := {}  as array
	local bValid   :={|| .T. }
	local bInit    :={|| EnchoiceBar( oQtdFil, bOk, bCancel,,aButtons )}
	local aColumns := {} as array
	local cProduto := aColPro[oBrwPro:At()][nPosPrd]
	local cColId   := AllTrim( oBrwPro:GetColumn(oBrwPro:ColPos()):GetID() ) as character
	local cFil     := "" as character
	local nX       := 0 as numeric
	local oSize    as object
	local oGroup   as object
	local oGetNec  as object
	local nGetNec  := 0 as numeric
	local oGetQtd  as object
	local nGetQtd  := 0 as numeric
	local oGetEmp  as object
	local nGetEmp  := 0 as numeric
	local oGetMed  as object
	local nGetMed  := 0 as numeric
	local nGetCom  := 0 as numeric
	local oGetCom  as object
	local nPosQte  := 0 as numeric
	local bVldCell := {|| _aProdFil[ aScan( _aProdFil, {|x| x[len(x)]+x[nPosPrd] == aProFil[oProFil:At()][len(aProFil[oProFil:At()])]+aProFil[oProFil:At()][nPosPrd] } ) ] := aProFil[oProFil:At()],;
						 nAux := 0,;
						 aEval( _aProdFil, {|x| iif( x[nPosPrd] == cProduto, nAux+= x[nPosNec], nil ) } ),;
						 nGetNec := nAux,;
						 oGetNec:CtrlRefresh(),;
						 .T. }

	Private aProFil  := {} as array
	Private oProFil  as object

	if oBrwPro:GetColumn(oBrwPro:ColPos()):GetID() == 'NECCOMP'
		
		// Quando a compra não for multi-filial, ou for multi-filial com entrega centralizada na filial corrente
		// (MV_X_PNC23), permite a edição diretamente no grid principal
		if ( len( _aFil ) == 1 .and. _aFil[1] == cFilAnt ) .or. entCent()
			lCanEdit := .T.
		else
			// Cria subvetor editável apenas com o produto selecionado
			if len( _aProdFil ) > 0
				for nX := 1 to len( _aProdFil )
					cFil := _aProdFil[nX][len(_aProdFil[nX])]		// Filial
					// Executa verificação apenas quando o produto for referente a linha selecionada.
					// Não filtra por fornecedor/loja: cada filial já tem exatamente um registro por
					// produto em _aProdFil (dedup por produto+filial em fLoadInf), e cada filial pode
					// ter calculado um "melhor fornecedor" diferente do fornecedor que ficou consolidado
					// na grid principal (que reflete apenas a primeira filial agregada) - filtrar por
					// fornecedor/loja aqui excluia silenciosamente essas filiais da tela "explodida",
					// fazendo a soma exibida ficar menor do que a quantidade total sugerida.
					if _aProdFil[nX][nPosPrd] == cProduto
						// Verifica se a filial já não foi adicionada anteriormente.
						if len( aProFil ) == 0 .or. aScan( aProFil, {|x| x[nPosPrd] == cProduto .and. x[len(x)] == cFil } ) == 0
							aAdd( aProFil, aClone( _aProdFil[nX] ) )
						endif

					endif
				next nX
			endif

			// Inicializa variáveis dos gets
			aEval( _aProdFil, {|x| iif( x[nPosPrd] == cProduto, nGetMed+= x[nPosCon], nil ) } )
			aEval( _aProdFil, {|x| iif( x[nPosPrd] == cProduto, nGetQtd+= x[nPosEmE], nil ) } )
			aEval( _aProdFil, {|x| iif( x[nPosPrd] == cProduto, nGetEmp+= x[nPosVen], nil ) } )
			aEval( _aProdFil, {|x| iif( x[nPosPrd] == cProduto, nGetNec+= x[nPosNec], nil ) } )
			aEval( _aProdFil, {|x| iif( x[nPosPrd] == cProduto, nGetCom+= x[nPosQtd], nil ) } )

			aAdd( aColumns, FWBrwColumn():New() )
			aColumns[len(aColumns)]:SetTitle( 'Filial' )
			aColumns[len(aColumns)]:SetData( &( "{|oBrw| aProFil[oBrw:At()]["+ cValToChar(len( aProFil[1] )) +"] }" ) )
			aColumns[len(aColumns)]:SetType( 'C' )
			aColumns[len(aColumns)]:SetAlign( 1 )		// Alinha a Esquerda
			aColumns[len(aColumns)]:SetSize( TAMSX3( 'C7_FILIAL' )[1] )
			aColumns[len(aColumns)]:SetPicture( "@!" )
			aColumns[len(aColumns)]:SetID( 'FILIAL' )

			aAdd( aColumns, FWBrwColumn():New() )
			aColumns[len(aColumns)]:SetTitle( 'Nome' )
			aColumns[len(aColumns)]:SetData( &( "{|oBrw| fName( aProFil[oBrw:At()]["+ cValToChar(len( aProFil[1] )) +"]) }" ) )
			aColumns[len(aColumns)]:SetType( 'C' )
			aColumns[len(aColumns)]:SetAlign( 1 )		// Alinha a Esquerda
			aColumns[len(aColumns)]:SetSize( len( SM0->M0_FILIAL ) )
			aColumns[len(aColumns)]:SetPicture( "@x" )
			aColumns[len(aColumns)]:SetID( 'NOME' )

			aAdd( aColumns, FWBrwColumn():New() )
			aColumns[len(aColumns)]:SetTitle( 'Qtde' )
			aColumns[len(aColumns)]:SetData( &( "{|oBrw| aProFil[oBrw:At()]["+ cValToChar( nPosNec ) +"] }" ) )
			aColumns[len(aColumns)]:SetType( 'N' )
			aColumns[len(aColumns)]:SetAlign( 2 )		// Alinha a Direita
			aColumns[len(aColumns)]:SetSize( TAMSX3( 'C7_QUANT' )[1] )
			aColumns[len(aColumns)]:SetDecimal( TAMSX3( 'C7_QUANT' )[2] )
			aColumns[len(aColumns)]:SetPicture( PesqPict( 'SC7', 'C7_QUANT' ) )
			aColumns[len(aColumns)]:SetID( 'NECCOMP' )

			aAdd( aColumns, FWBrwColumn():New() )
			aColumns[len(aColumns)]:SetTitle( 'Cons.Medio' )
			aColumns[len(aColumns)]:SetData( &( "{|oBrw| aProFil[oBrw:At()]["+ cValToChar( nPosCon ) +"] }" ) )
			aColumns[len(aColumns)]:SetType( 'N' )
			aColumns[len(aColumns)]:SetAlign( 2 )		// Alinha a Direita
			aColumns[len(aColumns)]:SetSize( 14 )
			aColumns[len(aColumns)]:SetDecimal( 4 )
			aColumns[len(aColumns)]:SetPicture( "@E 999,999,999.9999" )
			aColumns[len(aColumns)]:SetID( 'CONSMED' )
			
			// Colunas 12M/6M/3M/Mês Anterior lidas do snapshot pré-calculado (getSnpMed) - mesma fonte
			// usada pelo gráfico misto (fLoadAna), garantindo que os números sempre batem entre as telas
			aAdd( aColumns, FWBrwColumn():New() )
			aColumns[len(aColumns)]:SetTitle( 'Media 12M' )
			aColumns[len(aColumns)]:SetData( &( "{|oBrw| getSnpMed( aProFil[oBrw:At()]["+ cValToChar(len( aProFil[1] )) +"], aProFil[oBrw:At()]["+ cValToChar( nPosPrd ) +"] )[1] }" ) )
			aColumns[len(aColumns)]:SetType( 'N' )
			aColumns[len(aColumns)]:SetAlign( 2 )		// Alinha a Direita
			aColumns[len(aColumns)]:SetSize( 14 )
			aColumns[len(aColumns)]:SetDecimal( 4 )
			aColumns[len(aColumns)]:SetPicture( "@E 999,999,999.9999" )
			aColumns[len(aColumns)]:SetID( 'MEDIA12' )

			aAdd( aColumns, FWBrwColumn():New() )
			aColumns[len(aColumns)]:SetTitle( 'Media 6M' )
			aColumns[len(aColumns)]:SetData( &( "{|oBrw| getSnpMed( aProFil[oBrw:At()]["+ cValToChar(len( aProFil[1] )) +"], aProFil[oBrw:At()]["+ cValToChar( nPosPrd ) +"] )[2] }" ) )
			aColumns[len(aColumns)]:SetType( 'N' )
			aColumns[len(aColumns)]:SetAlign( 2 )		// Alinha a Direita
			aColumns[len(aColumns)]:SetSize( 14 )
			aColumns[len(aColumns)]:SetDecimal( 4 )
			aColumns[len(aColumns)]:SetPicture( "@E 999,999,999.9999" )
			aColumns[len(aColumns)]:SetID( 'MEDIA6' )

			aAdd( aColumns, FWBrwColumn():New() )
			aColumns[len(aColumns)]:SetTitle( 'Media 3M' )
			aColumns[len(aColumns)]:SetData( &( "{|oBrw| getSnpMed( aProFil[oBrw:At()]["+ cValToChar(len( aProFil[1] )) +"], aProFil[oBrw:At()]["+ cValToChar( nPosPrd ) +"] )[3] }" ) )
			aColumns[len(aColumns)]:SetType( 'N' )
			aColumns[len(aColumns)]:SetAlign( 2 )		// Alinha a Direita
			aColumns[len(aColumns)]:SetSize( 14 )
			aColumns[len(aColumns)]:SetDecimal( 4 )
			aColumns[len(aColumns)]:SetPicture( "@E 999,999,999.9999" )
			aColumns[len(aColumns)]:SetID( 'MEDIA3' )

			// "Mês Anterior": mês fechado anterior, lido do snapshot (CMANT via getSnpMed) - mesmo
			// conceito da barra "Mês Ant." do gráfico misto (antes chamada "Ult. Mês" e calculada ao
			// vivo com getMedia(...,1), que na verdade representava o mesmo período de "Mês Atual")
			aAdd( aColumns, FWBrwColumn():New() )
			aColumns[len(aColumns)]:SetTitle( 'Mês Anterior' )
			aColumns[len(aColumns)]:SetData( &( "{|oBrw| getSnpMed( aProFil[oBrw:At()]["+ cValToChar(len( aProFil[1] )) +"], aProFil[oBrw:At()]["+ cValToChar( nPosPrd ) +"] )[4] }" ) )
			aColumns[len(aColumns)]:SetType( 'N' )
			aColumns[len(aColumns)]:SetAlign( 2 )		// Alinha a Direita
			aColumns[len(aColumns)]:SetSize( 14 )
			aColumns[len(aColumns)]:SetDecimal( 4 )
			aColumns[len(aColumns)]:SetPicture( "@E 999,999,999.9999" )
			aColumns[len(aColumns)]:SetID( 'MESANT' )

			// "Mês Atual": quantidade de saída do dia 1 até hoje do mês corrente, calculada ao vivo
			// (não vem do snapshot - mês em andamento não é materializado pelo GMINDPRO) - mesma
			// fórmula/função usada na barra "Mês Atual" do gráfico misto
			aAdd( aColumns, FWBrwColumn():New() )
			aColumns[len(aColumns)]:SetTitle( 'Mês Atual' )
			aColumns[len(aColumns)]:SetData( &( "{|oBrw| getMedia( aProFil[oBrw:At()]["+ cValToChar(len( aProFil[1] )) +"], aProFil[oBrw:At()]["+ cValToChar( nPosPrd ) +"], 1 ) }" ) )
			aColumns[len(aColumns)]:SetType( 'N' )
			aColumns[len(aColumns)]:SetAlign( 2 )		// Alinha a Direita
			aColumns[len(aColumns)]:SetSize( 14 )
			aColumns[len(aColumns)]:SetDecimal( 4 )
			aColumns[len(aColumns)]:SetPicture( "@E 999,999,999.9999" )
			aColumns[len(aColumns)]:SetID( 'MESATU' )

			// Estoque Min./Max. por filial: indicador de produto (SBZ) quando cadastrado, senão cai no
			// cadastro geral do produto (B1_EMIN/B1_EMAX) - resolvido por getMinMax()
			aAdd( aColumns, FWBrwColumn():New() )
			aColumns[len(aColumns)]:SetTitle( 'Est. Minimo' )
			aColumns[len(aColumns)]:SetData( &( "{|oBrw| getMinMax( aProFil[oBrw:At()]["+ cValToChar(len( aProFil[1] )) +"], aProFil[oBrw:At()]["+ cValToChar( nPosPrd ) +"] )[1] }" ) )
			aColumns[len(aColumns)]:SetType( 'N' )
			aColumns[len(aColumns)]:SetAlign( 2 )		// Alinha a Direita
			aColumns[len(aColumns)]:SetSize( 11 )
			aColumns[len(aColumns)]:SetDecimal( 2 )
			aColumns[len(aColumns)]:SetPicture( "@E 999,999.99" )
			aColumns[len(aColumns)]:SetID( 'ESTMIN' )

			aAdd( aColumns, FWBrwColumn():New() )
			aColumns[len(aColumns)]:SetTitle( 'Est. Maximo' )
			aColumns[len(aColumns)]:SetData( &( "{|oBrw| getMinMax( aProFil[oBrw:At()]["+ cValToChar(len( aProFil[1] )) +"], aProFil[oBrw:At()]["+ cValToChar( nPosPrd ) +"] )[2] }" ) )
			aColumns[len(aColumns)]:SetType( 'N' )
			aColumns[len(aColumns)]:SetAlign( 2 )		// Alinha a Direita
			aColumns[len(aColumns)]:SetSize( 11 )
			aColumns[len(aColumns)]:SetDecimal( 2 )
			aColumns[len(aColumns)]:SetPicture( "@E 999,999.99" )
			aColumns[len(aColumns)]:SetID( 'ESTMAX' )

			aAdd( aColumns, FWBrwColumn():New() )
			aColumns[len(aColumns)]:SetTitle( 'Em Estoque' )
			aColumns[len(aColumns)]:SetData( &( "{|oBrw| aProFil[oBrw:At()]["+ cValToChar( nPosEmE ) +"] }" ) )
			aColumns[len(aColumns)]:SetType( 'N' )
			aColumns[len(aColumns)]:SetAlign( 2 )		// Alinha a Direita
			aColumns[len(aColumns)]:SetSize( 11 )
			aColumns[len(aColumns)]:SetDecimal( 2 )
			aColumns[len(aColumns)]:SetPicture( "@E 999,999.99" )
			aColumns[len(aColumns)]:SetID( 'ESTOQUE' )

			aAdd( aColumns, FWBrwColumn():New() )
			aColumns[len(aColumns)]:SetTitle( 'Empenhado' )
			aColumns[len(aColumns)]:SetData( &( "{|oBrw| aProFil[oBrw:At()]["+ cValToChar( nPosVen ) +"] }" ) )
			aColumns[len(aColumns)]:SetType( 'N' )
			aColumns[len(aColumns)]:SetAlign( 2 )		// Alinha a Direita
			aColumns[len(aColumns)]:SetSize( 11 )
			aColumns[len(aColumns)]:SetDecimal( 2 )
			aColumns[len(aColumns)]:SetPicture( "@E 999,999.99" )
			aColumns[len(aColumns)]:SetID( 'EMPENHO' )

			aAdd( aColumns, FWBrwColumn():New() )
			aColumns[len(aColumns)]:SetTitle( 'Comprado' )
			aColumns[len(aColumns)]:SetData( &( "{|oBrw| aProFil[oBrw:At()]["+ cValToChar( nPosQtd ) +"] }" ) )
			aColumns[len(aColumns)]:SetType( 'N' )
			aColumns[len(aColumns)]:SetAlign( 2 )		// Alinha a Direita
			aColumns[len(aColumns)]:SetSize( 11 )
			aColumns[len(aColumns)]:SetDecimal( 2 )
			aColumns[len(aColumns)]:SetPicture( "@E 999,999.99" )
			aColumns[len(aColumns)]:SetID( 'QTDCOMP' )
			
			// Cálculo de dimensões e objetos
			oSize := FWDefSize():New( .T. /* lEnchoiceBar */, .T. /* lFixo */, 600, .F. )
			oSize:AddObject( 'GRID', 100, 90, .T., .T. )
			oSize:AddObject( 'TOTAL', 100, 30, .T., .F. )
			oSize:lProp := .T.
			oSize:Process()
			
			oQtdFil := TDialog():New( oSize:aWindSize[1],oSize:aWindSize[2],oSize:aWindSize[3],oSize:aWindSize[4],;
						'Quantidades x Filial - '+ aColPro[oBrwPro:At()][nPosDes],,,,,CLR_BLACK,CLR_WHITE,,,.T.) 
			
			oGroup := TGroup():New( oSize:GetDimension( 'GRID', "LININI" ),;
									oSize:GetDimension( 'GRID', "COLINI" ),;
									oSize:GetDimension( 'GRID', "LINEND" ),;
									oSize:GetDimension( 'GRID', "COLEND" ), /* cTitle */,oQtdFil,,,.T.)

			// Replica a ordenação dos campos convergentes conforme o browse principal (oBrwPro)
			aColumns := ordProFil( aColumns )

			// Localiza a posição da coluna editável (Sug.Compra) após a reordenação
			nPosQte := aScan( aColumns, {|oCol| oCol:GetID() == 'NECCOMP' } )

			oProFil := FWBrowse():New( oGroup )
			oProFil:SetDataArray()
			oProFil:SetArray( aProFil )
			oProFil:DisableConfig()
			oProFil:DisableReport()
			oProFil:SetColumns( aColumns )
			oProFil:SetLineHeight( 20 )
			oProFil:SetEditCell( .T., bVldCell )
			oProFil:GetColumn(nPosQte):SetReadVar( "aProFil[oProFil:At()]["+ cValToChar( nPosNec ) +"]" )
			oProFil:GetColumn(nPosQte):lEdit := .T.
			oProFil:Activate()	

			nAux := oSize:Getdimension( 'TOTAL', 'COLINI' )
			oGetNec := TGet():New( oSize:Getdimension( 'TOTAL', 'LININI' ),;
									nAux,;
									{|u| if(PCount()==0,nGetNec,nGetNec:=u)},oQtdFil,080,011,"@E 999,999,999.99",,0,,,.F.,,.T.,,.F.,,.F.,.F.,,.F.,.F.,,'nGetNec',,,,.F.,.T.,,'Total Compra:', 1 )
			oGetNec:bWhen := {|| .F. }
			nAux += 90

			oGetQtd := TGet():New( oSize:Getdimension( 'TOTAL', 'LININI' ),;
									nAux,;
									{|u| if(PCount()==0,nGetQtd,nGetQtd:=u)},oQtdFil,080,011,"@E 999,999,999.99",,0,,,.F.,,.T.,,.F.,,.F.,.F.,,.F.,.F.,,'nGetQtd',,,,.F.,.T.,,'Qtde Atual:', 1 )
			oGetQtd:bWhen := {|| .F. }
			nAux += 90

			oGetEmp := TGet():New( oSize:Getdimension( 'TOTAL', 'LININI' ),;
									nAux,;
									{|u| if(PCount()==0,nGetEmp,nGetEmp:=u)},oQtdFil,080,011,"@E 999,999,999.99",,0,,,.F.,,.T.,,.F.,,.F.,.F.,,.F.,.F.,,'nGetEmp',,,,.F.,.T.,,'Empenhado:', 1 )
			oGetEmp:bWhen := {|| .F. }
			nAux += 90

			oGetMed := TGet():New( oSize:Getdimension( 'TOTAL', 'LININI' ),;
									nAux,;
									{|u| if(PCount()==0,nGetMed,nGetMed:=u)},oQtdFil,080,011,"@E 9,999,999.9999",,0,,,.F.,,.T.,,.F.,,.F.,.F.,,.F.,.F.,,'nGetMed',,,,.F.,.T.,,'Consumo/Dia:', 1 )
			oGetMed:bWhen := {|| .F. }
			nAux += 90

			oGetCom := TGet():New( oSize:Getdimension( 'TOTAL', 'LININI' ),;
									nAux,;
									{|u| if(PCount()==0,nGetCom,nGetCom:=u)},oQtdFil,080,011,"@E 9,999,999.9999",,0,,,.F.,,.T.,,.F.,,.F.,.F.,,.F.,.F.,,'nGetCom',,,,.F.,.T.,,'Comprado:', 1 )
			oGetCom:bWhen := {|| .F. }

			oQtdFil:Activate(,,,.T., bValid,,bInit)
			lCanEdit := .F.
		endif

	elseif oBrwPro:GetColumn(oBrwPro:ColPos()):GetID() == 'QTDBLOQ'

		// Deixa alterar apenas quando a filial posicionada for a filial que o usuário está logado
		if len( _aFil ) == 1 .and. _aFil[1] == cFilAnt .and. aColPro[oBrw:At()][nPosBlq] > 0
			_nQtBlq := aColPro[oBrw:At()][nPosBlq]
			lCanEdit := .T.
		else
			lCanEdit := .F.
		endif

	elseif oBrwPro:GetColumn(oBrwPro:ColPos()):GetID() == 'PRCVEN'

		// Só permite editar o preço de tabela diretamente na grid para usuários autorizados (mesma trava de "Aplicar" na Formação de Preços)
		lCanEdit := RetCodUsr() $ AllTrim( SuperGetMv( 'MV_X_PNC15',, '000000' ) ) .or. FWIsAdmin()

	elseif cColId == 'B1_EMIN' .or. cColId == 'B1_EMAX'

		// Estoque mínimo/máximo: guarda o valor da célula ao entrar na edição para devolvê-lo se o usuário cancelar a
		// gravação nas mensagens de grvMinMax (escolha das filiais ou aviso de alteração em outras filiais)
		_aMMAnt := { cProduto, cColId, aColPro[oBrwPro:At()][gtMain(cColId)] }
		lCanEdit := .T.

	endif

return lCanEdit

/*/{Protheus.doc} ordProFil
Reordena as colunas convergentes do browse de quantidades x filial (oProFil)
conforme a ordenação atual das colunas do browse principal (oBrwPro), de modo
que alterações de ordem feitas pelo usuário no grid principal sejam replicadas.
Apenas as colunas cujo ID coincide com o de uma coluna do browse principal são
reposicionadas; as colunas exclusivas (Filial, Nome e médias) permanecem fixas.
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 7/1/2026
@param aColumns, array, vetor de colunas (FWBrwColumn) do browse por filial
@return array, aColumns reordenado
/*/
static function ordProFil( aColumns )

	local aColMain := oBrwPro:GetColumns() as array
	local aMainOrd := {} as array
	local aConvIdx := {} as array
	local aConvCol := {} as array
	local aOrdCol  := {} as array
	local nX       := 0 as numeric
	local nPos     := 0 as numeric

	// Monta a ordem visual atual das colunas do browse principal (ignora colunas sem ID ou deletadas)
	if ValType( aColMain ) == 'A'
		for nX := 1 to len( aColMain )
			if ! Empty( aColMain[nX]:GetID() ) .and. ! aColMain[nX]:Deleted()
				aAdd( aMainOrd, AllTrim( aColMain[nX]:GetID() ) )
			endif
		next nX
	endif

	// Identifica as colunas convergentes (presentes também no browse principal) e as posições que ocupam
	for nX := 1 to len( aColumns )
		if aScan( aMainOrd, {|cId| cId == AllTrim( aColumns[nX]:GetID() ) } ) > 0
			aAdd( aConvIdx, nX )
			aAdd( aConvCol, aColumns[nX] )
		endif
	next nX

	// Ordena as colunas convergentes conforme a sequência do browse principal
	for nX := 1 to len( aMainOrd )
		nPos := aScan( aConvCol, {|oCol| AllTrim( oCol:GetID() ) == aMainOrd[nX] } )
		if nPos > 0
			aAdd( aOrdCol, aConvCol[nPos] )
		endif
	next nX

	// Reaplica as colunas convergentes reordenadas nas mesmas posições originalmente ocupadas
	for nX := 1 to len( aConvIdx )
		aColumns[ aConvIdx[nX] ] := aOrdCol[nX]
	next nX

return aColumns

/*/{Protheus.doc} fmtFilIn
Monta a lista de filiais entre aspas simples e separadas por vírgula, pronta para uso em uma
cláusula SQL "IN (...)", a partir de um array de códigos de filial
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 07/08/2026
@param aFil, array, códigos de filial
@return character, cList
/*/
static function fmtFilIn( aFil )

	local cList := "" as character

	aEval( aFil, {|x| cList += iif( ! Empty( cList ), ',', '' ) +"'"+ x +"'" } )

return cList

/*/{Protheus.doc} getMedia
Exibe média de consumo do produto na(s) filial(is) informada(s)
@type function
@version 12.1.2410
@author Jean Carlos Pandolfo Saggin
@since 11/09/2025
@param xFil, character/array, ID da filial, ou array com múltiplas filiais a consolidar (soma)
@param cProd, character, ID do produto
@param nMonth, numeric, quantos meses gostaria de analisar a média
@return numeric, nMedia
/*/
static function getMedia( xFil, cProd, nMonth )
	
	local nMedia  := 0 as numeric
	local cQuery  := "" as character
	local aPer    := {} as array
	local dAux1   := date()
	local nAux    := 0 as numeric
	local cDB     := TCGetDB()
	local cTmp    := "" as character
	local aFilGet := iif( ValType( xFil ) == 'A', xFil, { xFil } )

	aPer  := {}
	if nMonth == 1
		dAux1 := date()-Day(Date())
		dAux1+=1
		aAdd( aPer, dAux1 )
		aAdd( aPer, date() )
	else
		dAux1 := date()-Day(Date())
		nAux  := 1
		while nAux <= nMonth
			dAux1-= Day(dAux1)
			nAux++
		end
		dAux1+=1
		aAdd( aPer, dAux1 )
		aAdd( aPer, date()-Day(Date()) )
	endif

	cQuery := "SELECT COALESCE(SUM( TEMP.D2_QUANT ),0) SAIDAS FROM ( "
	cQuery += U_JSQRYSAI( cProd, aPer[1], aPer[2], aFilGet ) 
	if AllTrim(cDB) $ "ORACLE|SQLSERVER" 
		cQuery += ") TEMP "
	else
		cQuery += " ) AS TEMP "
	endif
	cTmp := MPSysOpenQuery( cQuery )
	if ! ( cTmp )->( EOF() )
		nMedia := Round(( cTmp )->SAIDAS/nMonth,4)
	endif

	( cTmp )->( DBCloseArea() )
return nMedia

/*/{Protheus.doc} getMesAnt
Função para obter a quantidade total vendida no último mês fechado (mês anterior ao corrente,
completo) - usada no tipo de período "Misto" do gráfico de sazonalidade (item 21a)
@type function
@version 20.0004
@author Visualize - Software e Inovação
@since 29/07/2026
@param cFil, character, filial a ser considerada
@param cProd, character, ID do produto
@return numeric, nTotal
/*/
static function getMesAnt( cFil, cProd )

	local nTotal := 0 as numeric
	local cQuery := "" as character
	local dFimAnt := date() - Day( date() ) as date			// Último dia do mês anterior (fechado)
	local dIniAnt := dFimAnt - Day( dFimAnt ) + 1 as date		// Primeiro dia do mês anterior
	local cDB    := TCGetDB()
	local cTmp   := "" as character

	cQuery := "SELECT COALESCE(SUM( TEMP.D2_QUANT ),0) SAIDAS FROM ( "
	cQuery += U_JSQRYSAI( cProd, dIniAnt, dFimAnt, {cFil} )
	if AllTrim(cDB) $ "ORACLE|SQLSERVER"
		cQuery += ") TEMP "
	else
		cQuery += " ) AS TEMP "
	endif
	cTmp := MPSysOpenQuery( cQuery )
	if ! ( cTmp )->( EOF() )
		nTotal := ( cTmp )->SAIDAS
	endif

	( cTmp )->( DBCloseArea() )
return nTotal

/*/{Protheus.doc} getSnpMed
Retorna as médias pré-calculadas (12M/6M/3M/mês anterior fechado) gravadas no snapshot
PNC_PROD_<empresa> para uma filial e produto específicos, sempre a partir do DTREF mais recente
gravado para aquela filial - não depende do parâmetro MV_X_PNC12 (que é escopado por filial e por
isso não reflete corretamente filiais cujo GMINDPRO rodou em dias diferentes). Fonte única usada
tanto pelo gráfico misto (fLoadAna) quanto pela tela "Quantidades x Filial" (PCOMPRE), garantindo
que os números sejam sempre coerentes entre as duas telas.
@type function
@version 20.0004
@author Jean Carlos Pandolfo Saggin
@since 23/08/2026
@param cFil, character, filial a ser considerada
@param cProd, character, ID do produto
@return array, { nCM12M, nCM06M, nCM03M, nCMAnt }
/*/
static function getSnpMed( cFil, cProd )

	local aRet    := { 0, 0, 0, 0 } as array
	local cQuery  := "" as character
	local cTable  := "PNC_PROD_"+ cEmpAnt as character
	local cTmp    := "" as character

	cQuery := "SELECT COALESCE(CM12M,0) CM12M, COALESCE(CM06M,0) CM06M, COALESCE(CM03M,0) CM03M, COALESCE(CMANT,0) CMANT " + CEOL
	cQuery += "FROM "+ cTable +" PNC " + CEOL
	cQuery += "WHERE PROD = '"+ cProd +"' AND FILIAL = '"+ cFil +"' AND D_E_L_E_T_ = ' ' " + CEOL
	cQuery += "  AND DTREF = ( SELECT MAX(DTREF) FROM "+ cTable +" PNC2 WHERE PNC2.FILIAL = '"+ cFil +"' AND PNC2.D_E_L_E_T_ = ' ' ) " + CEOL

	cTmp := MPSysOpenQuery( cQuery )
	if ! ( cTmp )->( EOF() )
		aRet := { ( cTmp )->CM12M, ( cTmp )->CM06M, ( cTmp )->CM03M, ( cTmp )->CMANT }
	endif
	( cTmp )->( DBCloseArea() )

return aRet

/*/{Protheus.doc} getMinMax
Retorna o estoque mínimo/máximo de um produto numa filial específica, com a mesma regra da leitura da grid (U_JSQRYINF)
e da edição (mmValFil): com o parâmetro MV_ARQPROD = SBZ na filial, o indicador de produto (SBZ) da filial quando
cadastrado, senão o cadastro do produto (SB1); com MV_ARQPROD = SB1, somente o cadastro do produto. Fonte usada pela
tela "Quantidades x Filial" (PCOMPRE)
@type function
@version 27.0005
@author Jean Carlos Pandolfo Saggin
@since 25/08/2026
@param cFil, character, filial a ser considerada
@param cProd, character, ID do produto
@return array, { nEMin, nEMax }
/*/
static function getMinMax( cFil, cProd )

	local lUsaInd := mmUsaInd() as logical
	local aRet    := {} as array

	aRet := { mmValFil( cFil, 'B1_EMIN', cProd, lUsaInd ), mmValFil( cFil, 'B1_EMAX', cProd, lUsaInd ) }

return aRet

/*/{Protheus.doc} updCarCom
Função para atualizar quantidade no carrinho de compra
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 11/25/2024
@param cProduto, character, Codigo do produto
/*/
static function updCarCom( cProduto )
	
	local nAux   := 0 as numeric
	local nQuant := 0 as numeric
	local nFil   := 0 as numeric

	if len( _aFil ) > 0
		for nFil := 1 to len( _aFil )

			nAux   := aScan( _aProdFil, {|x| x[nPosPrd] == cProduto .and. x[len(x)] == _aFil[nFil] } )
			nQuant := _aProdFil[nAux][nPosNec]

			// Valida se o produto já está no carrinho
			if aScan( aCarFil, {|x| x[carPos('C7_PRODUTO')] == cProduto .and. x[len(x)] == _aFil[nFil] } ) > 0
				aCarFil[ aScan( aCarFil, {|x| x[carPos('C7_PRODUTO')] == cProduto .and. x[len(x)] == _aFil[nFil] } ) ][ carPos('QUANT') ] := nQuant
				aCarFil[ aScan( aCarFil, {|x| x[carPos('C7_PRODUTO')] == cProduto .and. x[len(x)] == _aFil[nFil] } ) ][ carPos('TOTAL') ] := nQuant * aCarFil[ aScan( aCarFil, {|x| x[carPos('C7_PRODUTO')] == cProduto .and. x[len(x)] == _aFil[nFil] } ) ][ carPos('PRECO') ]
			endif

		next nFil
	endif

return Nil

/*/{Protheus.doc} getCboFil
Função para retornar o combo de filtro de filiais no gráfico de consumo
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 12/16/2024
@return array, vetor de filiais
/*/
static function getCboFil()

	local aCboFil := {} as array
	local cQuery  := "" as array
	local cAlias  := "" as character
	
	aAdd( aCboFil, 'XX=Todas' )
	aAdd( aCboFil, 'YY=Filtro Filiais' )
	
	// Query para leitura das filiais da empresa no SM0 (SYS_COMPANY)
	cQuery := "SELECT M0.M0_CODFIL, M0.M0_FILIAL FROM SYS_COMPANY M0 "
	cQuery += "WHERE M0.M0_CODIGO = '"+ cEmpAnt +"' " 
	cQuery += "  AND M0.D_E_L_E_T_ = ' ' "
	cAlias := MPSysOpenQuery( cQuery )

	if !( cALias )->( EOF() )
		while ! ( cAlias )->( EOF() )
			aAdd( aCboFil, AllTrim(( cAlias )->M0_CODFIL) + '='+ AllTrim( ( cAlias )->M0_FILIAL ) )
			( cAlias )->( DBSkip() )
		end
	endif
	( cAlias )->( DBCloseArea() )

return aCboFil

/*/{Protheus.doc} fName
Retorna nome reduzido da filial
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 12/17/2024
@param cFil, character, Codigo da filial
@return character, cName
/*/
static function fName( cFil )
	local cQuery := "" as character
	local cAlias := "" as character
	cQuery := "SELECT M0_FILIAL FROM SYS_COMPANY WHERE M0_CODIGO = '"+ cEmpAnt +"' AND M0_CODFIL = '"+ cFil +"' AND D_E_L_E_T_ = ' ' "
	cAlias := MPSysOpenQuery( cQuery )
	if !( cAlias )->( EOF() )
		cName := AllTrim( ( cAlias )->M0_FILIAL )
	endif
	( cAlias )->( DBCloseArea() )
return cName

/*/{Protheus.doc} alterFil
Função executada na troca de filial na tela do carrinho de compra
@type function
@version 28.0005
@author Jean Carlos Pandolfo Saggin
@since 12/17/2024
@param oBrowse, object, objeto do browse
@param cFil, character, filial selecionadda
/*/
static function alterFil( oBrowse, cCbo, cGetFor, cGetLoj )
	// O cabeçalho do carrinho vai junto para o ponto de entrada PEPNC02 localizar e preencher os campos customizados
	// (sem ele, a recarga do carrinho deixava esses campos vazios)
	Local aCarrinho := getCarrinho( cGetFor, cGetLoj, cCbo, aHeaCar )
	oBrowse:aCols := aClone( aCarrinho )
	oBrowse:ForceRefresh()
return Nil

/*/{Protheus.doc} getCarrinho
Função para fazer carrinho removendo campo filial utilizado apenas para controle
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 12/17/2024
@param cGetFor, character, Fornecedor
@param cGetLoj, character, Loja
@param cCbo, character, Filial
@param aHeader, array, Header do carrinho de compra
@return array, aCarrinho
/*/
static function getCarrinho( cGetFor, cGetLoj, cCbo, aHeader )
	
	local aCarrinho := {} as array
	local nCarrinho := 0 as numeric
	local lPEPNC02  := ExistBlock( 'PEPNC02' )		// Preparação dos dados do carrinho
	local aRetPE    := Nil
	local nX        := 0 as numeric
	
	for nX := 1 to len( aCarFil )
		if aCarFil[nX][carPos('C7_FORNECE')]+ aCarFil[nX][carPos('C7_LOJA')] + aCarFil[nX][len(aCarFil[nX])] == cGetFor + cGetLoj + cCbo	
			aAdd( aCarrinho, aClone( aCarFil[nX] ) )
			// Adiciona legenda para saber se produto tem observação preenchida
			if carPos( 'C7OBSM' ) > 0
				aCarrinho[len(aCarrinho)][carPos('C7OBSM')] := iif( !Empty( aCarFil[nX][carPos('C7OBSM')] ), LG_OBS, LG_NO_OBS )
			endif
		endif
	next nX

	if len( aCarrinho ) > 0
		for nCarrinho := 1 to len( aCarrinho )
			aDel( aCarrinho[nCarrinho], len(aCarrinho[nCarrinho]) )
			aSize( aCarrinho[nCarrinho], len(aCarrinho[nCarrinho])-1 )
		next nCarrinho
	endif

	if lPEPNC02		// Alteração de dados no carrinho de compras
		aRetPE := ExecBlock( 'PEPNC02', .F., .F., { aHeader, aCarrinho } )
		if ValType( aRetPE ) == 'A'
			aCarrinho := aClone( aRetPE )
		endif
	endif
		
return aCarrinho

/*/{Protheus.doc} dataProdUpd
Função para atualizar os vetores de produtos com os dados do carrinho após a manutenção
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 12/18/2024
@param aCols, array, vetor do browse do carrinho de compra
@param cCbo, character, filial selecionada
/*/
static function dataProdUpd( oBrw, cCbo )
	
	local aCols    := oBrw:aCols
	local nQuant   := 0 as numeric
	local nValue   := 0 as numeric
	local cReadVar := ReadVar()
	local nX       := 0 as numeric
	local nZ       := 0 as numeric
	local nAux     := 0 as numeric
	local nQtdSeg  := 0 as numeric
	local nValSeg  := 0 as numeric
	local cProduto := "" as character
	local nSomOtr  := 0 as numeric
	local nIdxFul  := 0 as numeric
	local oIdxCFl  := HMNew()	// aCarFil: chave produto+fornece+loja+filial -> posicao
	local oIdxPFl  := HMNew()	// _aProdFil (desta filial cCbo): chave produto -> posicao
	local oSomOtr  := HMNew()	// _aProdFil (demais filiais): chave produto -> soma de nPosNec
	local oIdxCol  := HMNew()	// aColPro: chave produto -> posicao
	local oIdxFul  := HMNew()	// aFullPro: chave produto -> posicao
	local lCentral := entCent() as logical	// Compra multi-filial com entrega centralizada na filial corrente (MV_X_PNC23)
	local oIdxPrd  := HMNew()	// _aProdFil (entrega centralizada): chave produto -> posição do grupo em aGrpIdx
	local aGrpIdx  := {} as array	// Posições de cada produto em _aProdFil, uma por filial (entrega centralizada)
	local nGrp     := 0 as numeric

	if len( aCols ) > 0
		
		// Indices auxiliares montados uma unica vez (O(M)) para substituir os aScan/aEval lineares
		// que rodavam uma vez POR LINHA do carrinho (O(N) cada), custando O(N x M) no total e
		// deixando a tela perceptivelmente lenta com carrinhos grandes
		for nZ := 1 to len( aCarFil )
			HMSet( oIdxCFl, aCarFil[nZ][carPos('C7_PRODUTO')] + aCarFil[nZ][carPos('C7_FORNECE')] + aCarFil[nZ][carPos('C7_LOJA')] + aCarFil[nZ][len(aCarFil[nZ])], nZ )
		next nZ

		for nZ := 1 to len( _aProdFil )
			if lCentral
				// Entrega centralizada: posições de todas as filiais do produto, para o rateio da quantidade da linha única
				nGrp := 0
				HMGet( oIdxPrd, _aProdFil[nZ][nPosPrd], @nGrp )
				if nGrp == 0
					aAdd( aGrpIdx, {} )
					nGrp := len( aGrpIdx )
					HMSet( oIdxPrd, _aProdFil[nZ][nPosPrd], nGrp )
				endif
				aAdd( aGrpIdx[nGrp], nZ )
			elseif _aProdFil[nZ][len(_aProdFil[nZ])] == cCbo
				HMSet( oIdxPFl, _aProdFil[nZ][nPosPrd], nZ )
			else
				nSomOtr := 0
				HMGet( oSomOtr, _aProdFil[nZ][nPosPrd], @nSomOtr )
				HMSet( oSomOtr, _aProdFil[nZ][nPosPrd], nSomOtr + _aProdFil[nZ][nPosNec] )
			endif
		next nZ

		for nZ := 1 to len( aColPro )
			HMSet( oIdxCol, aColPro[nZ][nPosPrd], nZ )
		next nZ

		for nZ := 1 to len( aFullPro )
			HMSet( oIdxFul, aFullPro[nZ][nPosPrd], nZ )
		next nZ

		for nX := 1 to len( aCols )

			cProduto := aCols[nX][carPos('C7_PRODUTO')]

			nQuant := 0
			if oBrw:aHeader[oBrw:oBrowse:ColPos()][2] == 'QUANT' .and. 'QUANT' $ cReadVar .and. nX == oBrw:nAt
				nQuant := &( cReadVar )
			else
				nQuant := aCols[nX][carPos('QUANT')]
			endif
			nValue := 0
			if oBrw:aHeader[oBrw:oBrowse:ColPos()][2] == 'PRECO' .and. 'PRECO' $ cReadVar .and. nX == oBrw:nAt
				nValue := &( cReadVar )
			else
				nValue := aCols[nX][carPos('PRECO')]
			endif
			nQtdSeg := 0
			if oBrw:oBrowse:ColPos() == carPos( 'QTSEGUM' ) .and. nX == oBrw:nAt
				nQtdSeg := M->QTSEGUM
			else
				nQtdSeg := aCols[nX][carPos('QTSEGUM')] 
			endif
			nValSeg := 0
			if oBrw:oBrowse:ColPos() == carPos( 'VALSEGUM' ) .and. nX == oBrw:nAt
				nValSeg := M->VALSEGUM
			else
				nValSeg := aCols[nX][carPos('VALSEGUM')]
			endif

			// Ajusta o vetor de origem do carrinho individual por filial
			nAux := 0
			HMGet( oIdxCFl, cProduto + cGetFor + cGetLoj + cCbo, @nAux )
			if nAux > 0
				aCarFil[nAux][carPos('QUANT')]      := nQuant
				aCarFil[nAux][carPos('PRECO')]      := nValue
				aCarFil[nAux][carPos('TOTAL')]      := nValue * nQuant
				aCarFil[nAux][carPos('QTSEGUM')]    := nQtdSeg 
				aCarFil[nAux][carPos('VALSEGUM')]   := nValSeg
			endif

			if lCentral
				// Entrega centralizada (MV_X_PNC23): a linha do carrinho (filial corrente) tem a quantidade total do produto,
				// rateada entre as filiais analisadas para manter a soma por filial igual ao total exibido na grid
				nGrp := 0
				HMGet( oIdxPrd, cProduto, @nGrp )
				if nGrp > 0
					distNec( aGrpIdx[nGrp], nQuant )
					for nZ := 1 to len( aGrpIdx[nGrp] )
						_aProdFil[ aGrpIdx[nGrp][nZ] ][nPosNeg] := nValue
					next nZ
				endif
			else
				// Ajusta o vetor que armazena dados do produto x filial
				nAux := 0
				HMGet( oIdxPFl, cProduto, @nAux )
				if nAux > 0 
					_aProdFil[nAux][nPosNec] := nQuant		
					_aProdFil[nAux][nPosNeg] := nValue
				endif

				// Soma quantidade geral por produto a ser comprado (esta filial + soma pre-calculada das demais)
				nSomOtr := 0
				HMGet( oSomOtr, cProduto, @nSomOtr )
				nQuant := nSomOtr + nQuant
			endif

			// Verifica se consegue encontrar o produto no vetor de produtos
			nAux := 0
			HMGet( oIdxCol, cProduto, @nAux )
			
			// Percorre vetor alterando quantidade genérica por produto
			if nAux > 0 
				aColPro[nAux][nPosNec] := nQuant
				aColPro[nAux][nPosNeg] := nValue

				// Replace no vetor de backup
				nIdxFul := 0
				HMGet( oIdxFul, cProduto, @nIdxFul )
				if nIdxFul > 0
					aFullPro[nIdxFul] := aClone( aColPro[nAux] )
				endif
			endif

			// if AllTrim( oBrw:aHeader[oBrw:oBrowse:ColPos()][2] ) == 'C7OBSM'
			// 	// Ajusta o vetor de origem do carrinho individual por filial
			// 	nAux := aScan( aCarFil, {|x| x[carPos('C7_PRODUTO')] == aCols[nX][carPos('C7_PRODUTO')] .and. x[carPos('C7_FORNECE')] == cGetFor .and. x[carPos('C7_LOJA')] == cGetLoj .and. x[len(x)] == cCbo } )
			// 	if nAux > 0
			// 		aCarFil[nAux][carPos('C7OBSM')] := oBrw:aCols[nX][carPos('C7OBSM')]
			// 	endif
			// endif

		next nX
	endif

	oBrwPro:UpdateBrowse()

return Nil

/*/{Protheus.doc} entCent
Indica se a análise corrente usa a entrega centralizada da compra multi-filial: parâmetro MV_X_PNC23 igual a 2 na
filial de acesso e seleção de filiais diferente de apenas a própria filial de acesso. Nesse modo o carrinho recebe uma
única linha por produto, na filial corrente, com a demanda somada de todas as filiais selecionadas, e a quantidade
sugerida é editada direto na grid principal. Fora dele (padrão), cada filial recebe a sua própria demanda
@type function
@version 26.0001
@author Jean Carlos Pandolfo Saggin
@since 30/10/2026
@return logical, lCentral - .T. quando a entrega está centralizada na filial corrente
/*/
static function entCent()

	local lCentral := .F. as logical

	if Type( 'lEntCen' ) == 'L' .and. Type( '_aFil' ) == 'A'
		if lEntCen
			lCentral := ! ( len( _aFil ) == 1 .and. _aFil[1] == cFilAnt )
		endif
	endif

return lCentral

/*/{Protheus.doc} idxProd
Posições do produto no vetor de produtos por filial (_aProdFil), uma por filial analisada
@type function
@version 26.0001
@author Jean Carlos Pandolfo Saggin
@since 30/10/2026
@param cProduto, character, código do produto
@return array, aIdx
/*/
static function idxProd( cProduto )

	local aIdx := {} as array
	local nX   := 0 as numeric

	for nX := 1 to len( _aProdFil )
		if _aProdFil[nX][nPosPrd] == cProduto
			aAdd( aIdx, nX )
		endif
	next nX

return aIdx

/*/{Protheus.doc} pesoNec
Pesos para ratear uma quantidade do produto entre as filiais: a sugestão de compra atual de cada filial ou, quando
todas estiverem zeradas, o consumo médio de cada uma (zero quando não houver nenhum dos dois)
@type function
@version 26.0001
@author Jean Carlos Pandolfo Saggin
@since 30/10/2026
@param aIdx, array, posições do produto em _aProdFil (idxProd)
@return array, aPeso
/*/
static function pesoNec( aIdx )

	local aPeso   := {} as array
	local nSomPes := 0 as numeric
	local nX      := 0 as numeric

	for nX := 1 to len( aIdx )
		aAdd( aPeso, Max( _aProdFil[ aIdx[nX] ][nPosNec], 0 ) )
		nSomPes += aPeso[nX]
	next nX

	if nSomPes == 0
		for nX := 1 to len( aIdx )
			aPeso[nX] := Max( _aProdFil[ aIdx[nX] ][nPosCon], 0 )
		next nX
	endif

return aPeso

/*/{Protheus.doc} ratQtd
Rateia uma quantidade proporcionalmente aos pesos, com duas casas decimais (mesmo critério de fGrpCalNec): item de
peso zero não recebe parte e a diferença de arredondamento vai para a maior parte, fechando a soma com o total
@type function
@version 26.0001
@author Jean Carlos Pandolfo Saggin
@since 30/10/2026
@param aPeso, array, pesos (pesoNec)
@param nTotal, numeric, quantidade a ratear
@return array, aParte - parte de cada peso (vazio quando a soma dos pesos for zero)
/*/
static function ratQtd( aPeso, nTotal )

	local aParte  := {} as array
	local nSomPes := 0 as numeric
	local nSoma   := 0 as numeric
	local nMaior  := 0 as numeric
	local nX      := 0 as numeric

	for nX := 1 to len( aPeso )
		nSomPes += aPeso[nX]
	next nX

	if nSomPes > 0
		for nX := 1 to len( aPeso )
			aAdd( aParte, Round( nTotal * aPeso[nX] / nSomPes, 2 ) )
			nSoma += aParte[nX]
			if aPeso[nX] > 0 .and. ( nMaior == 0 .or. aParte[nX] > aParte[nMaior] )
				nMaior := nX
			endif
		next nX
		aParte[nMaior] += nTotal - nSoma
	endif

return aParte

/*/{Protheus.doc} distNec
Rateia a quantidade total de compra do produto entre as suas filiais em _aProdFil (entrega centralizada), na proporção
da demanda de cada uma, mantendo a soma por filial igual ao total da grid e do carrinho - é essa soma que a grid,
a tela de quantidades por filial e o recálculo da sugestão (fGrpCalNec) usam. Sem demanda nem consumo em nenhuma
filial, a quantidade fica na filial corrente (ou na primeira filial do produto)
@type function
@version 26.0001
@author Jean Carlos Pandolfo Saggin
@since 30/10/2026
@param aIdx, array, posições do produto em _aProdFil (idxProd)
@param nTotal, numeric, quantidade total do produto
/*/
static function distNec( aIdx, nTotal )

	local aParte := {} as array
	local nSoma  := 0 as numeric
	local nAlvo  := 0 as numeric
	local nX     := 0 as numeric

	for nX := 1 to len( aIdx )
		nSoma += _aProdFil[ aIdx[nX] ][nPosNec]
	next nX

	// Soma por filial já igual ao total: nada a redistribuir
	if len( aIdx ) > 0 .and. Abs( nSoma - nTotal ) >= 0.005
		aParte := ratQtd( pesoNec( aIdx ), nTotal )
		if len( aParte ) == 0
			for nX := 1 to len( aIdx )
				aAdd( aParte, 0 )
				if nAlvo == 0 .and. AllTrim( _aProdFil[ aIdx[nX] ][ len( _aProdFil[ aIdx[nX] ] ) ] ) == AllTrim( cFilAnt )
					nAlvo := nX
				endif
			next nX
			if nAlvo == 0
				nAlvo := 1
			endif
			aParte[nAlvo] := nTotal
		endif
		for nX := 1 to len( aIdx )
			_aProdFil[ aIdx[nX] ][nPosNec] := aParte[nX]
		next nX
	endif

return Nil

/*/{Protheus.doc} filQtd
Separa por filial a quantidade de um produto incluída em pedido/solicitação com entrega centralizada, na proporção da
demanda de cada filial analisada, para que a atualização da grid após a inclusão (fAtuPosPed) abata de cada filial a
sua parte. Sem demanda nem consumo nas filiais, a quantidade fica toda na filial de entrega
@type function
@version 26.0001
@author Jean Carlos Pandolfo Saggin
@since 30/10/2026
@param cProduto, character, código do produto
@param nQtd, numeric, quantidade incluída
@param cFilEnt, character, filial de entrega (filial corrente)
@return array, aPartes - { { cFilial, nQtd }, ... }
/*/
static function filQtd( cProduto, nQtd, cFilEnt )

	local aIdx    := idxProd( cProduto ) as array
	local aParte  := ratQtd( pesoNec( aIdx ), nQtd ) as array
	local aPartes := {} as array
	local nX      := 0 as numeric

	for nX := 1 to len( aParte )
		if aParte[nX] != 0
			aAdd( aPartes, { _aProdFil[ aIdx[nX] ][ len( _aProdFil[ aIdx[nX] ] ) ], aParte[nX] } )
		endif
	next nX

	if len( aPartes ) == 0
		aPartes := { { cFilEnt, nQtd } }
	endif

return aPartes

/*/{Protheus.doc} addPrdOk
Acumula um produto incluído com sucesso em pedido/solicitação no vetor usado para atualizar a grid sem nova consulta
(fAtuPosPed). Na entrega centralizada, a quantidade é separada entre as filiais analisadas (filQtd)
@type function
@version 26.0001
@author Jean Carlos Pandolfo Saggin
@since 30/10/2026
@param aProdOk, array, (referência) vetor { cProduto, nQtd, cFilial }
@param cProduto, character, código do produto
@param nQtd, numeric, quantidade incluída
@param cFilOk, character, filial do pedido/solicitação
@param lCentral, logical, entrega centralizada na filial corrente (MV_X_PNC23)
/*/
static function addPrdOk( aProdOk, cProduto, nQtd, cFilOk, lCentral )

	local aPartes := {} as array
	local nAch    := 0 as numeric
	local nX      := 0 as numeric

	if lCentral
		aPartes := filQtd( cProduto, nQtd, cFilOk )
	else
		aPartes := { { cFilOk, nQtd } }
	endif

	for nX := 1 to len( aPartes )
		nAch := aScan( aProdOk, {|x| x[1] == cProduto .and. x[3] == aPartes[nX][1] } )
		if nAch > 0
			aProdOk[nAch][2] += aPartes[nX][2]
		else
			aAdd( aProdOk, { cProduto, aPartes[nX][2], aPartes[nX][1] } )
		endif
	next nX

return Nil

/*/{Protheus.doc} cenLin
Posição da linha única do produto no carrinho por filial (aCarFil) na entrega centralizada (filial corrente)
@type function
@version 26.0001
@author Jean Carlos Pandolfo Saggin
@since 30/10/2026
@param cProduto, character, código do produto
@return numeric, nLin - zero quando o produto não está no carrinho da filial corrente
/*/
static function cenLin( cProduto )
return aScan( aCarFil, {|x| x[carPos('C7_PRODUTO')] == cProduto .and. AllTrim( x[len(x)] ) == AllTrim( cFilAnt ) } )

/*/{Protheus.doc} carSeg
Recalcula a segunda unidade de medida (quantidade e valor) de uma linha do carrinho por filial (aCarFil)
@type function
@version 26.0001
@author Jean Carlos Pandolfo Saggin
@since 30/10/2026
@param nLin, numeric, posição da linha em aCarFil
/*/
static function carSeg( nLin )

	local nQtdSeg := ConvUM( aCarFil[nLin][carPos('C7_PRODUTO')], aCarFil[nLin][carPos('QUANT')], 0 /* nQtdSeg */, 2 /* nRetQtd */ ) as numeric

	aCarFil[nLin][carPos('QTSEGUM')] := nQtdSeg
	if nQtdSeg > 0
		aCarFil[nLin][carPos('VALSEGUM')] := Round( aCarFil[nLin][carPos('TOTAL')] / nQtdSeg, 2 )
	else
		aCarFil[nLin][carPos('VALSEGUM')] := 0
	endif

return Nil

/*/{Protheus.doc} carAdd
Inclui a demanda do produto na linha do carrinho de uma filial (aCarFil): soma na linha que o produto já tiver nessa
filial ou cria a linha a partir da linha consolidada do carrinho (aCarCom). Usada na entrega distribuída (uma linha por
filial) e na centralizada (MV_X_PNC23, linha única na filial corrente), sem nunca duplicar o produto numa filial
@type function
@version 26.0004
@author Jean Carlos Pandolfo Saggin
@since 30/10/2026
@param aBase, array, linha consolidada do produto no carrinho (aCarCom), modelo da nova linha
@param nQtd, numeric, quantidade a incluir (demanda da filial ou, na entrega centralizada, somada das filiais)
@param nPreco, numeric, preço negociado da quantidade incluída (zero mantém o preço da linha)
@param cFilEnt, character, filial da linha do carrinho (na entrega centralizada, a filial corrente)
/*/
static function carAdd( aBase, nQtd, nPreco, cFilEnt )

	local nLin    := aScan( aCarFil, {|x| x[carPos('C7_PRODUTO')] == aBase[carPos('C7_PRODUTO')] .and. AllTrim( x[len(x)] ) == AllTrim( cFilEnt ) } ) as numeric
	local aLinFil := {} as array

	if nLin > 0
		if nPreco <= 0
			nPreco := aCarFil[nLin][carPos('PRECO')]
		endif
		aCarFil[nLin][carPos('TOTAL')] += nQtd * nPreco
		aCarFil[nLin][carPos('QUANT')] += nQtd
		aCarFil[nLin][carPos('PRECO')] := aCarFil[nLin][carPos('TOTAL')] / aCarFil[nLin][carPos('QUANT')]
	else
		aLinFil := aClone( aBase )
		aLinFil[carPos('QUANT')] := nQtd
		aLinFil[carPos('TOTAL')] := nQtd * aLinFil[carPos('PRECO')]
		if ! Empty( aConfig[26] )
			aLinFil[carPos('C7_LOCAL')] := aConfig[26]
		else
			aLinFil[carPos('C7_LOCAL')] := RetField( 'SB1', 1, FWxFilial( 'SB1' ) + aLinFil[carPos('C7_PRODUTO')], 'B1_LOCPAD' )
		endif
		aAdd( aLinFil, cFilEnt )
		aAdd( aCarFil, aLinFil )
		nLin := len( aCarFil )
	endif

	carSeg( nLin )

return Nil

/*/{Protheus.doc} cenQtd
Atualiza a quantidade da linha única do produto no carrinho da filial corrente (entrega centralizada)
@type function
@version 26.0001
@author Jean Carlos Pandolfo Saggin
@since 30/10/2026
@param cProduto, character, código do produto
@param nQtd, numeric, quantidade total do produto
/*/
static function cenQtd( cProduto, nQtd )

	local nLin := cenLin( cProduto ) as numeric

	if nLin > 0
		aCarFil[nLin][carPos('QUANT')] := nQtd
		aCarFil[nLin][carPos('TOTAL')] := nQtd * aCarFil[nLin][carPos('PRECO')]
		carSeg( nLin )
	endif

return Nil

/*/{Protheus.doc} carPrc
Atualiza o preço do produto em todas as suas linhas do carrinho por filial (aCarFil), recalculando o total e a segunda
unidade com a quantidade de cada linha (na entrega centralizada - MV_X_PNC23 - é a linha única da filial corrente)
@type function
@version 26.0004
@author Jean Carlos Pandolfo Saggin
@since 30/10/2026
@param cProduto, character, código do produto
@param nPreco, numeric, preço negociado
/*/
static function carPrc( cProduto, nPreco )

	local nLin := 0 as numeric

	for nLin := 1 to len( aCarFil )
		if aCarFil[nLin][carPos('C7_PRODUTO')] == cProduto
			aCarFil[nLin][carPos('PRECO')] := nPreco
			aCarFil[nLin][carPos('TOTAL')] := nPreco * aCarFil[nLin][carPos('QUANT')]
			carSeg( nLin )
		endif
	next nLin

return Nil

static function cenGrd( cProduto, nQtd )

	local nPos := 0 as numeric

	distNec( idxProd( cProduto ), nQtd )

	nPos := aScan( aColPro, {|x| x[nPosPrd] == cProduto } )
	if nPos > 0
		aColPro[nPos][nPosNec] := nQtd
	endif
	nPos := aScan( aFullPro, {|x| x[nPosPrd] == cProduto } )
	if nPos > 0
		aFullPro[nPos][nPosNec] := nQtd
	endif

return Nil

/*/{Protheus.doc} cenCar
Reúne na filial corrente (entrega centralizada) as linhas do carrinho separadas por filial, somando quantidade, total,
frete e desconto por produto, fornecedor e loja - usado ao retomar um processo salvo com a entrega distribuída depois
que o parâmetro MV_X_PNC23 passou a centralizar a entrega
@type function
@version 26.0001
@author Jean Carlos Pandolfo Saggin
@since 30/10/2026
/*/
static function cenCar()

	local aNovo  := {} as array
	local lMudou := .F. as logical
	local nLin   := 0 as numeric
	local nX     := 0 as numeric

	for nX := 1 to len( aCarFil )
		if ! AllTrim( aCarFil[nX][ len( aCarFil[nX] ) ] ) == AllTrim( cFilAnt )
			lMudou := .T.
		endif
		nLin := aScan( aNovo, {|x| x[carPos('C7_PRODUTO')] + x[carPos('C7_FORNECE')] + x[carPos('C7_LOJA')] ==;
								   aCarFil[nX][carPos('C7_PRODUTO')] + aCarFil[nX][carPos('C7_FORNECE')] + aCarFil[nX][carPos('C7_LOJA')] } )
		if nLin == 0
			aAdd( aNovo, aClone( aCarFil[nX] ) )
			aNovo[ len( aNovo ) ][ len( aNovo[ len( aNovo ) ] ) ] := cFilAnt
		else
			aNovo[nLin][carPos('QUANT')] += aCarFil[nX][carPos('QUANT')]
			aNovo[nLin][carPos('TOTAL')] += aCarFil[nX][carPos('TOTAL')]
			if carPos( 'C7_VALFRE' ) > 0
				aNovo[nLin][carPos('C7_VALFRE')] += aCarFil[nX][carPos('C7_VALFRE')]
			endif
			if carPos( 'C7_VLDESC' ) > 0
				aNovo[nLin][carPos('C7_VLDESC')] += aCarFil[nX][carPos('C7_VLDESC')]
			endif
			if carPos( 'C7OBSM' ) > 0 .and. Empty( aNovo[nLin][carPos('C7OBSM')] )
				aNovo[nLin][carPos('C7OBSM')] := aCarFil[nX][carPos('C7OBSM')]
			endif
			if aNovo[nLin][carPos('QUANT')] > 0
				aNovo[nLin][carPos('PRECO')] := aNovo[nLin][carPos('TOTAL')] / aNovo[nLin][carPos('QUANT')]
			endif
		endif
	next nX

	if lMudou
		aCarFil := aNovo
		for nX := 1 to len( aCarFil )
			carSeg( nX )
		next nX
		saveData( 'carrinho_filial', aCarFil, aHeaCar )
	endif

return Nil

/*/{Protheus.doc} repQtd
Replicação de quantidade no carrinho (Ctrl+R): reflete a nova quantidade da linha na grid principal. Na entrega
centralizada a linha tem o total do produto (cenGrd); na distribuída, a linha é a parte da filial do carrinho e a grid
recebe a soma das filiais
@type function
@version 26.0003
@author Jean Carlos Pandolfo Saggin
@since 30/10/2026
@param cProduto, character, código do produto
@param nQtd, numeric, quantidade da linha do carrinho
@param nProFil, numeric, posição do produto na filial do carrinho em _aProdFil (zero quando não existir)
@param nLinPro, numeric, posição do produto na grid principal (zero quando não existir)
@param lCentral, logical, entrega centralizada na filial corrente (MV_X_PNC23)
/*/
static function repQtd( cProduto, nQtd, nProFil, nLinPro, lCentral )

	local nQtdPro := 0 as numeric
	local nX      := 0 as numeric

	if lCentral
		cenGrd( cProduto, nQtd )
	elseif nProFil > 0
		_aProdFil[nProFil][nPosNec] := nQtd
		for nX := 1 to len( _aProdFil )
			if _aProdFil[nX][nPosPrd] == cProduto
				nQtdPro += _aProdFil[nX][nPosNec]
			endif
		next nX
		if nLinPro > 0
			aColPro[nLinPro][nPosNec] := nQtdPro
		endif
	endif

return Nil

/*/{Protheus.doc} repPrc
Replicação de preço no carrinho (Ctrl+R): reflete o novo preço na filial do carrinho em _aProdFil e na grid principal,
quando o produto existir em cada uma delas
@type function
@version 26.0003
@author Jean Carlos Pandolfo Saggin
@since 30/10/2026
@param nProFil, numeric, posição do produto na filial do carrinho em _aProdFil (zero quando não existir)
@param nLinPro, numeric, posição do produto na grid principal (zero quando não existir)
@param nPreco, numeric, preço negociado
/*/
static function repPrc( nProFil, nLinPro, nPreco )

	if nProFil > 0
		_aProdFil[nProFil][nPosNeg] := nPreco
	endif
	if nLinPro > 0
		aColPro[nLinPro][nPosNeg] := nPreco
	endif

return Nil

/*/{Protheus.doc} recFilNec
Recalcula em memória a projeção e a sugestão de compra bruta de uma filial do produto em _aProdFil (mesmas fórmulas de
fLoadInf, sem ajuste de lote - aplicado depois por fGrpCalNec) após mudar a quantidade em pedido/solicitação dessa
filial. Linhas da análise reversa de estruturas (origem E) mantêm a sugestão materializada pelo job
@type function
@version 26.0003
@author Jean Carlos Pandolfo Saggin
@since 30/10/2026
@param nRow, numeric, posição da filial do produto em _aProdFil
/*/
static function recFilNec( nRow )

	local nAtual  := 0 as numeric
	local nDiv    := 0 as numeric
	local nPrj    := 0 as numeric
	local aInfPrd := {} as array

	if nRow > 0 .and. ! _aProdFil[nRow][nPosOri] == 'E'

		nAtual := _aProdFil[nRow][nPosEmE]
		if aConfig[24] == 'S'
			nAtual -= _aProdFil[nRow][nPosVen]
		endif
		nDiv := _aProdFil[nRow][nPosCon]
		if nDiv == 0
			nDiv := 0.0001		// protege contra divisão por zero, mesmo critério de fGrpCalNec
		endif
		nPrj := Round( ( nAtual - _aProdFil[nRow][nPosEMi] + _aProdFil[nRow][nPosQtd] ) / nDiv, 0 )
		if nPrj > 999
			nPrj := 999
		elseif nPrj < 0
			nPrj := 0
		endif
		_aProdFil[nRow][nPosDur] := nPrj

		aInfPrd := { nSpinBx /*nDias*/,;
					 _aProdFil[nRow][nPosLdT] /*nLdTime*/,;
					 nPrj,;
					 _aProdFil[nRow][nPosCon] /*nConMed*/,;
					 _aProdFil[nRow][nPosLtM] /*nLotMin*/,;
					 _aProdFil[nRow][nPosQtE] /*nQtdEmb*/,;
					 _aProdFil[nRow][nPosLtE] /*nLotEco*/,;
					 _aProdFil[nRow][nPosEMi] /*nEstSeg*/,;
					 _aProdFil[nRow][nPosEmE] /*nQtdEst*/,;
					 _aProdFil[nRow][nPosVen] /*nQtdEmp*/,;
					 _aProdFil[nRow][nPosQtd] /*nQtdPed*/,;
					 _aProdFil[nRow][nPosSol] /*nQtdSol*/,;
					 _aProdFil[nRow][nPosOrd] /*nQtdOrd*/ }
		_aProdFil[nRow][nPosNec] := fCalNec( aInfPrd, cPerfil, .T. /*lSkipLot*/ )

	endif

return Nil

/*/{Protheus.doc} avEntCen
Valida a combinação da entrega centralizada da compra multi-filial (MV_X_PNC23 = 2) com o modo de cálculo multi-filial
Individual por Filial (configuração da filial corrente). Nessa combinação o pedido é gerado inteiro para a filial
corrente, mas cada filial só enxerga os pedidos e solicitações em aberto dela mesma: ao recarregar a análise, as
demais filiais voltam a sugerir a compra da demanda já atendida, com risco de compra em dobro. Sem pergunta, exibe o
aviso uma única vez para cada combinação de filiais e modo de cálculo (não repete a cada atualização da análise);
com pergunta, pede a confirmação do usuário para continuar
@type function
@version 26.0005
@author Jean Carlos Pandolfo Saggin
@since 30/10/2026
@param lPergunta, logical, .T. pergunta se o usuário quer continuar; .F. (padrão) apenas avisa
@return logical, lSegue - .F. somente quando o usuário optou por não continuar
/*/
static function avEntCen( lPergunta )

	local lSegue   := .T. as logical
	local cDoc     := "pedido" as character
	local cChave   := "" as character
	local cFalha   := "" as character
	local cConseq  := "" as character
	local cSolucao := "" as character
	local nX       := 0 as numeric

	default lPergunta := .F.

	if entCent() .and. ! aConfig[33] == '2'

		if Type( '_cPedSol' ) == 'C' .and. _cPedSol == '2'
			cDoc := "solicitação"
		endif
		cFalha   := 'A compra multi-filial está com a entrega centralizada na filial '+ AllTrim( cFilAnt ) +' (parâmetro MV_X_PNC23 = 2), '+;
					'mas o modo de cálculo multi-filial desta filial está como Individual por Filial.'
		cConseq  := 'O '+ cDoc +' é gerado inteiro para a filial '+ AllTrim( cFilAnt ) +' e cada filial só considera os pedidos e '+;
					'solicitações em aberto dela mesma. Ao recarregar a análise (F5 ou na próxima abertura do painel), as demais '+;
					'filiais voltam a sugerir a compra da demanda já atendida por esse '+ cDoc +', com risco de compra em dobro.'
		cSolucao := 'Altere o Modo de Cálculo Multi-Filial para Pool/Consolidado nos parâmetros internos (F12) da filial '+;
					AllTrim( cFilAnt ) +', ou volte o parâmetro MV_X_PNC23 para 1 (entrega distribuída: cada filial recebe a sua demanda).'

		if lPergunta
			if ssWebOn()
				// Nova interface: a confirmação foi feita na página antes da geração
				lSegue := _lWebOk
			else
				lSegue := MsgYesNo( cFalha +'<br><br>'+ cConseq +'<br><br>'+ cSolucao +'<br><br>Deseja gerar o '+ cDoc +' mesmo assim?',;
									'Entrega centralizada' )
			endif
		else
			// Avisa uma única vez para cada combinação de filiais e modo de cálculo
			for nX := 1 to len( _aFil )
				cChave += AllTrim( _aFil[nX] ) +','
			next nX
			cChave := aConfig[33] +'|'+ cChave
			if Type( 'cAvEntCen' ) == 'C' .and. ! cChave == cAvEntCen
				cAvEntCen := cChave
				if ssWebOn()
					cSSAvEC := cFalha +' '+ cConseq +' '+ cSolucao		// Exibido pela página
				else
					hlp( 'ENTREGA CENTRALIZADA', cFalha +' '+ cConseq, cSolucao )
				endif
			endif
		endif

	elseif ! lPergunta .and. Type( 'cAvEntCen' ) == 'C'
		// Combinação corrigida: volta a avisar se o problema reaparecer
		cAvEntCen := ""
	endif

return lSegue

/*/{Protheus.doc} peForCar
Chama o ponto de entrada GMPAICOM01 na troca do fornecedor do carrinho de compras (ajuste da condição de pagamento e
dos dados do carrinho) somente quando ele existir no ambiente, evitando erro na troca do fornecedor nos clientes que
não possuem o ponto de entrada compilado
@type function
@version 26.0006
@author Jean Carlos Pandolfo Saggin
@since 30/10/2026
@param cGetCon, character, (referência) condição de pagamento
@param cGetDes, character, (referência) descrição da condição de pagamento
@param cGetFor, character, fornecedor
@param cGetLoj, character, loja do fornecedor
/*/
static function peForCar( cGetCon, cGetDes, cGetFor, cGetLoj )

	if ExistBlock( 'GMPAICOM01' )
		ExecBlock( 'GMPAICOM01', .F., .F., @cGetCon, @cGetDes, cGetFor, cGetLoj, @aCarFil, @aHeaCar )
	endif

return Nil

/*/{Protheus.doc} pflManut
Outras Ações > Perfis de Cálculo: abre o cadastro de perfis (U_JSPERFIL) posicionado no perfil em uso e, quando algum
perfil mudou, descarta as fórmulas em cache, atualiza os perfis do combo (mantendo o perfil em uso ou voltando ao
padrão, quando ele foi excluído) e recalcula a sugestão de compra
@type function
@version 27.0001
@author Jean Carlos Pandolfo Saggin
@since 02/11/2026
/*/
static function pflManut()

	local aItens := {} as array
	local bTroca as codeblock
	local nPos   := 0 as numeric

	if U_JSPERFIL( cPerfil )
		hFormula := Nil
		if Empty( U_JSPFLFRM( cPerfil ) )
			cPerfil := U_JSPFLDEF()
		endif
		aItens := U_JSPFLCBO( cPerfil )
		nPos   := aScan( aItens, {|x| Left( x, Len( AllTrim( cPerfil ) ) + 1 ) == AllTrim( cPerfil ) +'=' } )
		// Atualiza o combo sem disparar o recálculo da troca de perfil, feito uma única vez logo abaixo
		bTroca := oCboPer:bChange
		oCboPer:bChange := {|| .T. }
		oCboPer:SetItems( aItens )
		if nPos > 0
			oCboPer:Select( nPos )
		endif
		oCboPer:bChange := bTroca
		oCboPer:Refresh()
		pflTroca()
	endif

return Nil

/*/{Protheus.doc} pflTroca
Recalcula em memória a sugestão de compra com o perfil de cálculo em uso (troca no combo ou fórmula alterada)
@type function
@version 27.0001
@author Jean Carlos Pandolfo Saggin
@since 02/11/2026
/*/
static function pflTroca()

	Processa( {|| chgFilter( 3 ), oBrwPro:SetArray( aColPro ), oBrwPro:UpdateBrowse() }, 'Aguarde!',;
			  'Recalculando a sugestão de compra com o perfil '+ AllTrim( cPerfil ) +'...' )

return Nil

/*/{Protheus.doc} gPos
Função para retornar posição de um campo contido no grid do tipo MsNewGetDados
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 12/18/2024
@param oGrid, object, objeto do grid
@param cField, character, nome do cajpo
@return numeric, nPos
/*/
static function gPos( oGrid, cField )
return aScan( oGrid:aHeader, {|x| AllTrim( x[2] ) == AllTrim( cField ) } )

/*/{Protheus.doc} getDatInc
* A T E N Ç Ã O * NECESSARIO ESTAR POSICIONADO NA SB1 PARA EXECUTAR A FUNCAO
Função para retornar data da inclusao do produto no sistema (se houver)
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 12/30/2024
@param dIni, date, data de inicio das análises
@return date, dDatInc
/*/
static function getDatInc( dIni )
	
	local dDatInc := StoD( '20100101' )

	// Valida existência de campo customizado que armazena data da inclusao do produto
	if SB1->( FieldPos( 'B1_X_DTINC' ) ) > 0 .and. !Empty( SB1->B1_X_DTINC )
		dDatInc := SB1->B1_X_DTINC
	elseif SB1->( FieldPos( 'B1_USERLGI' ) ) > 0
		dDatInc := CtoD( FWLeUserlg( 'B1_USERLGI', 2 ) )
	else
		dDatInc := StoD( " " )
	endif

	// Valida conteúdo retornado pelo log de usuários
	if dDatInc < StoD( '20100101' )
		dDatInc := StoD( '20100101' )
	EndIf

	if dIni > dDatInc
		dDatInc := dIni
	endif

return dDatInc

/*/{Protheus.doc} outPuts
Função para exibir as saídas de um determinado produto, seja por consumo no processo produtivo ou pela venda
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 1/15/2025
@param cProduto, character, ID do produto
/*/
static function outPuts( cProduto )

	local aFields   := {} as array
	local aColumns  := {} as array
	local oBrwOut as object
	local bOk       := {|| oOutPuts:End() }
	local bCancel   := {|| oOutPuts:End() }
	local aButtons  := {{"PRTDATA", {|| oBrwOut:Report() }, 'Gerar Relatório' }}
	local bValid    := {|| .T. }
	local bInit     := {|| EnchoiceBar( oOutPuts, bOk, bCancel, , aButtons ),;
						   Processa( {|| makeTot(oBrwOut, dDe, dAte, _aFil ),;
						   oOutPuts:Refresh() }, 'Aguarde...', 'Rastreando dados do produto...' ) }
	local nFields   := 0 as numeric
	local cType     := "" as character
	local oLayer    as object
	local oWinMov   as object
	local cQuery    := "" as character
	local dDe       := StoD("")
	local dAte      := CtoD( SubStr( AllTrim( SuperGetMv( 'MV_X_PNC12',,"" ) ), 1, 10 ) ) 
	local nDUteis   := 0 as numeric
	local nAux      := 0 as numeric
	local cDescri   := AllTrim( RetField( 'SB1', 1, FWxFilial( 'SB1' ) + cProduto, 'B1_DESC' ) )
	local cDB       := TCGetDB()

	private oDocPrd as object
	private nDocPrd := 0 as numeric
	private oDocTot as object
	private nDocTot := 0 as numeric
	private oIndGiro as object
	private nIndGiro := 0 as numeric
	private oClassif as object
	private cClassif := "" as character
	Private oOutPuts as object
	private oWinRes  as object
	private oQtdSai  as object
	private nQtdSai  := 0 as numeric
	
	// Define período de análise das movimentações de saída conforme parâmetros 
	if aConfig[15] == 'C'		// Verifica configurações de dias (corridos ou úteis)
		dDe := dAte-aConfig[14]
	Else
		nDUteis := 0
		nAux    := 0
		While nDUteis < aConfig[14]
			nDUteis := DateWorkDay( dAte - nAux, dAte, .T. /* lSaturday */, .F. /* lSunday */, .F. /* lHoliday */ )
			nAux++
		EndDo
		dDe := dAte - nAux
	EndIf

	aAdd( aColumns, FWBrwColumn():new() )
	aColumns[len(aColumns)]:SetTitle( 'Tipo Saída' )
	aColumns[len(aColumns)]:SetType( 'C' )
	aColumns[len(aColumns)]:SetSize( 10 )
	aColumns[len(aColumns)]:SetDecimal( 0 )
	aColumns[len(aColumns)]:SetAlign( 1 )
	aColumns[len(aColumns)]:SetData( &('{|| iif( TIPO == "P", "Produção", "Venda" ) }') )
	aColumns[len(aColumns)]:SetPicture( "@x" )
	
	aFields := { "D2_FILIAL", "D2_DOC", "D2_SERIE", "D2_EMISSAO", "D2_CLIENTE", "D2_LOJA", "A1_NOME", "D2_LOCAL", "D2_QUANT" }
	for nFields := 1 to len( aFields )
		cType := GetSX3Cache( aFields[nFields], 'X3_TIPO' )
		aAdd( aColumns, FWBrwColumn():new() )
		aColumns[len(aColumns)]:SetTitle( AllTrim(GetSX3Cache( aFields[nFields], 'X3_TITULO' )) )
		aColumns[len(aColumns)]:SetType( cType )
		aColumns[len(aColumns)]:SetSize( GetSX3Cache( aFields[nFields], 'X3_TAMANHO' ) )
		aColumns[len(aColumns)]:SetDecimal( GetSX3Cache( aFields[nFields], 'X3_DECIMAL' ) )
		aColumns[len(aColumns)]:SetAlign( iif( cType == "N", 2, iif( cType $ 'M|C', 1, 0 ) ) )
		aColumns[len(aColumns)]:SetData( &('{|| '+ iif( cType == 'D', 'StoD(', '' ) + aFields[nFields] + iif( cType == 'D', ')', '' ) +' }') )
		aColumns[len(aColumns)]:SetPicture( AllTrim(GetSX3Cache( aFields[nFields], 'X3_PICTURE' )) )
	next nFields

	// Query para leitura dos dados de saída do produto
	cQuery += "SELECT TEMP.* FROM ( "
	cQuery += U_JSQRYSAI( cProduto, dDe, dAte, _aFil )
	if AllTrim(cDB) $ "ORACLE|SQLSERVER" 
		cQuery += ") TEMP "
	else
		cQuery += ") AS TEMP "
	endif
	cQuery += "ORDER BY TEMP.D2_FILIAL, TEMP.D2_EMISSAO, TEMP.D2_DOC, TEMP.A1_NOME "

	oOutPuts := TDialog():New( 0, 0, 600, MsAdvSize()[5]*0.9, 'Saídas de '+ cDescri +' de '+ DtoC( dDe ) +' até '+ DtoC( dAte ), , , , , CLR_BLACK, CLR_WHITE, , , .T. )

	oLayer := FWLayer():New()
	oLayer:Init( oOutPuts, .F. /* lCloseButton */ )
	oLayer:AddLine( 'LINE01', 30, .F. )
	oLayer:AddLine( 'LINE02', 68, .F. )
	
	oLayer:AddColumn( 'COL01', 100, .F., 'LINE01' )
	oLayer:AddColumn( 'COL02', 100, .F., 'LINE02' )

	oLayer:AddWindow( 'COL01', 'WIN01', 'Totalizadores'      , 100, .F., .F., {|| Nil }, 'LINE01', {|| Nil } )
	oLayer:AddWindow( 'COL02', 'WIN02', 'Movimentos de Saída', 100, .F., .F., {|| Nil }, 'LINE02', {|| Nil } )
	
	oWinRes := oLayer:GetWinPanel( 'COL01', 'WIN01', 'LINE01' )
	oWinMov := oLayer:GetWinPanel( 'COL02', 'WIN02', 'LINE02' )

	oDocPrd := TGet():New( 06, 04, {|u| if(PCount()==0,nDocPrd,nDocPrd:=u) }, oWinRes, 60, 12, "@E 999,999",,0,Nil,,.F.,,.T. /* lPixel */,,.F.,{|| .F. }/* bWhen */,;
						.F.,.F.,/* bChange */,/* lReadOnly */,.F.,,'nDocPrd',,,,.T.,.F.,,'Saídas Produto', 1 )

	oDocTot := TGet():New( 06, 74, {|u| if(PCount()==0,nDocTot,nDocTot:=u) }, oWinRes, 60, 12, "@E 999,999",,0,Nil,,.F.,,.T. /* lPixel */,,.F.,{|| .F. }/* bWhen */,;
						.F.,.F.,/* bChange */,/* lReadOnly */,.F.,,'nDocTot',,,,.T.,.F.,,'Total Saídas', 1 )
	
	oIndGiro := TGet():New( 06, 144, {|u| if(PCount()==0,nIndGiro,nIndGiro:=u) }, oWinRes, 60, 12, "@E 999.999999",,0,Nil,,.F.,,.T. /* lPixel */,,.F.,{|| .F. }/* bWhen */,;
						.F.,.F.,/* bChange */,/* lReadOnly */,.F.,,'nIndGiro',,,,.T.,.F.,,'Índice Incidência', 1 )

	oClassif := TGet():New( 06, 214, {|u| if(PCount()==0,cClassif,cClassif:=u) }, oWinRes, 80, 12, "@x",,0,Nil,,.F.,,.T. /* lPixel */,,.F.,{|| .F. }/* bWhen */,;
						.F.,.F.,/* bChange */,/* lReadOnly */,.F.,,'cClassif',,,,.T.,.F.,,'Classificação', 1 )

	oQtdSai  := TGet():New( 30, 04, {|u| if(PCount()==0,nQtdSai,nQtdSai:=u) }, oWinRes, 80, 12, "@E 999,999,999.99",,0,Nil,,.F.,,.T. /* lPixel */,,.F.,{|| .F. }/* bWhen */,;
						.F.,.F.,/* bChange */,/* lReadOnly */,.F.,,'nQtdSai',,,,.T.,.F.,,'Quant.Saída', 1 )

	oBrwOut := FWBrowse():New( oWinMov )
	oBrwOut:SetDataQuery()
	oBrwOut:SetColumns( aColumns )
	oBrwOut:SetQuery( cQuery )
	oBrwOut:SetAlias( 'SAITMP' )
	oBrwOut:DisableReport()
	oBrwOut:DisableConfig()
	oBrwOut:SetLineHeight( 20 )
	oBrwOut:Activate()

	oOutPuts:Activate(,,,.T., bValid,, bInit)

return Nil

/*/{Protheus.doc} makeTot
Função para atualizar totalizadores da tela de detalhamento dos movimentos de saída
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 1/15/2025
@param oBrowse, object, objeto do browse
@param dDe, date, inicio da faixa de análise
@param dAte, date, final da faixa de data
@param _aFil, array, vetor de filiais selecionadas pelo usuário
/*/
static function makeTot( oBrowse, dDe, dAte, _aFil )
	
	local cAlias   := oBrowse:Alias()
	local aArea    := ( cAlias )->( GetArea() )
	local aDocsPrd := {} as array
	local cQuery   := "" as character
	local cTmp     := "" as character
	local cDB      := TCGETDB()

	ProcRegua( 4 )
	IncProc( 'Identificando saídas com o produto...' )
	nQtdSai := 0
	( cAlias )->( DBGoTop() )
	while ! ( cAlias )->( EOF() )

		if len( aDocsPrd ) == 0 .or. aScan( aDocsPrd, {|x| AllTrim(x[1]) + AllTrim(x[2]) == AllTrim(( cAlias )->D2_DOC) + AllTrim(( cAlias )->D2_SERIE) } ) == 0
			aAdd( aDocsPrd, { ( cAlias )->D2_DOC, ( cAlias )->D2_SERIE } )
		endif
		nQtdSai += ( cAlias )->D2_QUANT
		( cAlias )->( DBSkip() )
	end
	nDocPrd := len( aDocsPrd )

	IncProc( 'Identificando número total de saídas' )
	cQuery := "SELECT COUNT( DISTINCT CONCAT( TEMP.D2_DOC, TEMP.D2_SERIE ) ) QTD_SAIDAS FROM ( "
	cQuery += U_JSQRYSAI( Nil, dDe, dAte, _aFil ) 
	if AllTrim(cDB) $ "ORACLE|SQLSERVER" 
		cQuery += ") TEMP "
	else
		cQuery += " ) AS TEMP "
	endif
	cTmp := MPSysOpenQuery( cQuery )
	if ! ( cTmp )->( EOF() )
		nDocTot := ( cTmp )->QTD_SAIDAS
	endif
	( cTmp )->( DBCloseArea() )

	IncProc( 'Calculando índices...' ) 
	nIndGiro := ( nDocPrd / nDocTot ) * 100
	
	if nIndGiro >= aConfig[10]
		cClassif := "Itens Críticos"
	elseif  nIndGiro >= aConfig[11] .and. nIndGiro <=  (aConfig[10]-0.000001)
		cClassif := "Alto Giro"
	elseif nIndGiro >= aConfig[12] .and. nIndGiro <= (aConfig[11]-0.000001)
		cClassif := "Médio Giro"
	elseif nIndGiro >= aConfig[13] .and. nIndGiro <= (aConfig[12]-0.000001)
		cClassif := "Baixo Giro"
	else
		cClassif := "Sem Giro"
	endif

	oDocPrd:CtrlRefresh()
	oDocTot:CtrlRefresh()
	oIndGiro:CtrlRefresh()
	oClassif:CtrlRefresh()
	oQtdSai:CtrlRefresh()

	restArea( aArea )
return Nil

/*/{Protheus.doc} countDays
Função para contar quantidade de dias de uma faixa de datas (uteis ou corridos)
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 11/09/2025
@param dDe, date, data inicial
@param dAte, date, data final
@return numeric, nDays
/*/
static function countDays( dDe, dAte )
	local nDays := 0 as numeric
	if aConfig[15] == 'U'
		nDays := DateWorkDay( dDe, dAte, .T. /* lSaturday */, .F. /* lSunday */, .F. /* lHoliday */ )
	elseif aConfig[15] == 'C'
		nDays := DateWorkDay( dDe, dAte, .T. /* lSaturday */, .T. /* lSunday */, .T. /* lHoliday */ )
	endif
return nDays

/*/{Protheus.doc} printBrw
Função para gerar processo de extração dos dados de análise dos produtos
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 2/6/2025
@param oBrowse, object, objeto do browse
/*/
static function printBrw( oBrowse )
	
	local aArea := getArea()
	local oReport as object

	oReport := repPrdDef()
	oReport:PrintDialog()																																																																								

	restArea( aArea )
return Nil

/*/{Protheus.doc} repPrdDef
Função que gera o modelo do relatório no formato TReport
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 2/7/2025
@return object, oReport
/*/
static function repPrdDef()
	
	local oReport  as object
	local bReport  := {|oReport| repPrtProd( oReport ) }
	local oSection as object
	local oColumns := oBrwPro:GetColumns()
	local nCol     := 0 as numeric

	oReport := TReport():New( "GMPAICOM",;
							  "Análise de Produtos para Compra",;
							  Nil,;
							  bReport,;
							  Nil )
	oReport:SetTotalInLine( .F. )
	oReport:lParamPage := .F.
	oReport:oPage:SetPaperSize( 9 )			// Default tamanho A4
	oReport:cFontBody := 'Courier New'
	oReport:nFontBody := 6
	oReport:nLineHeight := 30
	oReport:SetLandscape()					// Formato default paisagem

	oSection := TRSection():New( oReport,;
								 "Produtos Analisados",;
								 { "QRY_AUX" } )
	
	oSection:SetTotalInLine( .F. )
	oSection:SetHeaderSection( .T. )		// Imprime cabecalho da seção

	// Algoritmo para identificar colunas ativas do browse e criar as TRCell dinamicamente
	if ValType( oColumns ) == 'A'
		for nCol := 1 to len( oColumns )
			if ! Empty( oColumns[nCol]:GetID() ) .and. !oColumns[nCol]:Deleted()
				TRCell():New( oSection /* oSection */,; 
							oColumns[nCol]:GetID() /* cFieldID */,; 
							"QRY_AUX" /* cMainAlias */,;
							oColumns[nCol]:GetTitle() /* cTitle */,;
							oColumns[nCol]:GetPicture() /* cPicture */,;
							oColumns[nCol]:GetSize() /* nSize */,;
							.T. /* lPixels */,;
							&('{|| '+ oColumns[nCol]:ReadVar() +'}') /* bPrinterCodeBlock */,;
							iif( oColumns[nCol]:GetAlign() == 0, "CENTER", iif( oColumns[nCol]:GetAlign() == 1, "LEFT", "RIGHT" ) ) /* cAlign */,;
							Nil /* cHeaderAlign */,;
							Nil /* lCellBreak */,;
							Nil /* nColSpace */,;
							Nil /* lAutoSize */,;
							Nil /* nClrBack */,;
							Nil /* nClrFore */,;
							Nil /* lBold */ )
			endif
		next nCol
	endif
	
return oReport

/*/{Protheus.doc} repPrtProd
Função para imprimir o relatório utilizando o modelo criado anteriormente
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 2/7/2025
@param oReport, object, Model do relatório
/*/
static function repPrtProd( oReport )
	
	local aArea    := getArea()
	local oSection := oReport:Section(1)
	local nLine    := 0 as numeric
	local nLineOld := oBrwPro:At()

	oReport:SetMeter( len( aColPro ) )	
	if len( aColPro ) > 0

		oSection:Init()
		for nLine := 1 to len( aColPro )
			
			oBrwPro:GoTo( nLine )

			oReport:SetMsgPrint( 'Imprimindo registro '+ cValToChar( nLine )  +' de '+ cValToChar( len( aColPro ) ) )
			oReport:IncMeter()
			oSection:PrintLine()

		next nLine

		oBrwPro:GoTo( nLineOld )
		oSection:Finish()

	endif

	restArea( aArea )
return Nil

/*/{Protheus.doc} manutProd
Função de chamada da rotina de manutenção de produtos usando modelo MVC
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 2/7/2025
@param cProduto, character, ID do produto
/*/
static function manutProd( cProduto )
	
	local cFunOld := FunName()

	DBSelectArea( 'SB1' )
	SB1->( DBSetOrder( 1 ) )
	if SB1->( DBSeek( FWxFilial( 'SB1' ) + cProduto ) )
		SetFunName( 'MATA010' )
		If FWExecView( 'Manutenção do Produto', 'MATA010', MODEL_OPERATION_UPDATE ) == 0
			Processa( {|lEnd| fLoadInf(,,@lEnd) }, 'Aguarde!','Executando filtro de produtos...', .T. )			
		endif
		SetFunName( cFunOld )
	endif
return Nil

/*/{Protheus.doc} mrpRemove
Função para remover o produto do MRP
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 2/8/2025
@param cProduto, character, ID do produto
@return logical, lSuccess
/*/
static function mrpRemove( cProduto )
	
	local cFunOld := FunName()
	local aFields := {} as array
	local lSuccess := .F. as logical
	
	Private INCLUI := .F. as logical
	Private ALTERA := .T. as logical

	DBSelectArea( 'SB1' )
	SB1->( DBSetOrder( 1 ) )
	if SB1->( DBSeek( FWxFilial( 'SB1' ) + cProduto ) )

		// Verifica se realmente quer remover o produto dos cálculos do MRP
		if MsgYesNo( 'Está certo(a) de que quer remover este produto dos cálculos do MRP? Se possuir Ordens de Produção '+;
					'que utilizem este produto como matéria-prima, os empenhos não serão gerados!', 'A T E N Ç Ã O !' )

			SetFunName( 'MATA010' )
			aAdd( aFields, { "B1_FILIAL", FWxFilial( "SB1" ), Nil } )
			aAdd( aFields, { "B1_COD", cProduto, Nil } )
			aAdd( aFields, { "B1_MRP", 'N' } )
			If FWMVCRotAuto( FWLoadModel( 'MATA010' ), "SB1", MODEL_OPERATION_UPDATE, {{"SB1MASTER", aFields}} ,,.T.)
				lSuccess := .T.
				Processa( {|lEnd| fLoadInf(,,@lEnd) }, 'Aguarde!','Executando filtro de produtos...', .T. )			
			endif
			SetFunName( cFunOld )

		endif
	endif

	SetFunName( cFunOld )
return lSuccess

/*/{Protheus.doc} updProFor
Função de atualização do vínculo entre produto e fornecedor
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 2/25/2025
@param cProduto, character, ID do produto
@param cFornece, character, ID do fornecedor
@param cLoja, character, Loja do fornecedor
@param lRemover, logical, Indica se o vínculo deve ser removido
@param cCodPrF, character, Código do produto no fornecedor (A5_CODPRF) - opcional, grava/atualiza quando informado
@return logical, lSuccess
/*/
static function updProFor( cProduto, cFornece, cLoja, lRemover, cCodPrF )
	
	local lSuccess := .F. as logical
	default lRemover := .F.
	default cCodPrF  := ""

	if lRemover
		DBSelectArea( 'SA5' )
		SA5->( DBSetOrder( 1 ) )	// Filial + Fornece + Loja + Produto
		if SA5->( DBSeek( FWxFilial( 'SA5' ) + PADR(AllTrim(cFornece),tamsx3('A5_FORNECE')[1],' ') + PADR(AllTrim(cLoja),TAMSX3('A5_LOJA')[1],' ') + cProduto ) )
			RecLock( 'SA5', .F. )
			SA5->( DBDelete() )
			SA5->( MsUnlock() )
			lSuccess := .T.
		endif
	else
		// Quando fornecedor ou loja estiverem vazios, ignora o processo de vínculo entre produto e fornecedor
		if ! Empty( cFornece ) .and. ! Empty( cLoja )

			if aConfig[22] == '1'		// Fabricante
				
				// Atualiza vínculo de produto com o fabricante
				DBSelectArea( 'SB1' )
				SB1->( DBSetOrder( 1 ) )		// Filial + Cod
				if SB1->( DBSeek( FWxFilial( 'SB1' ) + cProduto ) )
					if SB1->B1_PROC != cFornece .or. SB1->B1_LOJPROC != cLoja
						RecLock( 'SB1', .F. )
						SB1->B1_PROC := cFornece
						SB1->B1_LOJPROC := cLoja
						SB1->( MsUnlock() )
						lSuccess := .T.
					endif
				endif

			else	// Produto x Fornecedor ou histórico

				DBSelectArea( 'SA5' )
				SA5->( DBSetOrder( 1 ) )	// Filial + Fornece + Loja + Produto
				if ! SA5->( DBSeek( FWxFilial( 'SA5' ) + cFornece + cLoja + cProduto ) )
					RecLock( 'SA5', .T. )
					SA5->A5_FILIAL  := FWxFilial( 'SA5' )
					SA5->A5_FORNECE := cFornece
					SA5->A5_LOJA    := cLoja
					SA5->A5_NOMEFOR := RetField( "SA2", 1, FWxFilial( 'SA2' ) + cFornece + cLoja, 'A2_NOME' )
					SA5->A5_PRODUTO := cProduto
					SA5->A5_NOMPROD := RetField( "SB1", 1, FWxFilial( 'SB1' ) + cProduto, 'B1_DESC' )
					SA5->A5_CHAVE   := newKey()
					if ! Empty( cCodPrF )
						SA5->A5_CODPRF := cCodPrF
					endif
					SA5->( MsUnlock() )
					lSuccess := .T.
				elseif ! Empty( cCodPrF ) .and. AllTrim( SA5->A5_CODPRF ) != AllTrim( cCodPrF )
					// Vínculo já existia: apenas atualiza o código do produto no fornecedor quando informado e diferente
					RecLock( 'SA5', .F. )
					SA5->A5_CODPRF := cCodPrF
					SA5->( MsUnlock() )
					lSuccess := .T.
				endif

			endif

		endif

	endif

return lSuccess

/*/{Protheus.doc} priceSupplier
Função para obter o preço do fornecedor (tabela ou histórico)
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 2/27/2025
@param cProduto, character, ID do produto
@param cFornece, character, ID do fornecedor
@param cLoja, character, Loja do fornecedor
@return numeric, nPrice
/*/
static function priceSupplier( cProduto, cFornece, cLoja )
	
	local aArea  := getArea()
	local nPrice := 0  as numeric
	local cQuery := "" as character
	local cAlias := "" as character
	local lIsPA  := U_JSISPA( cProduto )

	if ! lIsPA

		cQuery := "SELECT AIB_PRCCOM FROM "+ RetSqlName( "AIB" ) +" AIB " 

		cQuery += "INNER JOIN "+ RetSqlName( 'AIA' ) +" AIA "
		cQuery += " ON AIA.AIA_FILIAL = '"+ FWxFIlial( 'AIA' ) +"' "
		cQuery += "AND AIA.AIA_CODFOR = AIB.AIB_CODFOR "
		cQuery += "AND AIA.AIA_LOJFOR = AIB.AIB_LOJFOR "
		cQuery += "AND AIA.AIA_CODTAB = AIB.AIB_CODTAB "
		cQuery += "AND '"+ DtoS(dDataBase) +"' >= AIA.AIA_DATDE " 
		cQuery += "AND '"+ DtoS(dDataBase) +"' <= CASE WHEN AIA.AIA_DATATE = '"+ Space(8) +"' THEN '99999999' ELSE AIA.AIA_DATATE END "
		cQuery += "AND AIA.D_E_L_E_T_ = ' ' "

		cQuery += "WHERE AIB.AIB_FILIAL = '"+ FWxFilial( "AIB" ) +"' "
		cQuery += "  AND AIB.AIB_CODFOR = '"+ cFornece +"' "
		cQuery += "  AND AIB.AIB_LOJFOR = '"+ cLoja +"' "
		cQuery += "  AND AIB.AIB_CODPRO = '"+ cProduto +"' "
		cQuery += "  AND AIB.AIB_DATVIG <= '"+ DtoS( dDataBase ) +"' "
		cQuery += "  AND AIB.D_E_L_E_T_ = ' ' "

		cAlias := MPSysOpenQuery( cQuery )
		DBSelectArea( cAlias )
		if ! ( cAlias )->( EOF() )
			nPrice := ( cAlias )->AIB_PRCCOM
		endif
		( cAlias )->( DBCloseArea() )

		// Quando não houver preço de tabela, utiliza o último preço conforme a origem configurada (ULTORI):
		// 1=Última Nota de Entrada (default) ou 2=Último Pedido de Compra (pode ainda não ter sido atendido pelo fornecedor)
		if nPrice == 0
			if aConfig[32] == '2'
				nPrice := lastOC( cProduto )
			else
				nPrice := lastPrice( cProduto, cFornece, cLoja )
			endif
		endif
	else
		nPrice := 0
	endif

	restArea( aArea )
return nPrice

/*/{Protheus.doc} doHeadCar
Cria o header do carrinho de compra pra poder ler as variáveis de referência de colunas
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 3/6/2025
@return array, aReturn[aHeaderEx,aCarAlt] 
/*/
static function doHeadCar()

	local aHeaderEx := {} as array
	local aAlter    := {"QUANT","PRECO","TOTAL","DATPRF","C7_LOCAL","C7_OBSM","C7_IPI", "QTSEGUM", "VALSEGUM" }
	Local aFields   := {"C7_PRODUTO","C7_DESCRI","C7_UM","QUANT","PRECO","TOTAL","DINICOM","DATPRF","C7_LOCAL",;
						"C7OBSM","C7_SEGUM","QTSEGUM","VALSEGUM","C7_CC","C7_IPI","C7_VLDESC","C7_FORNECE", "C7_LOJA" } 
	local lUsaFrete := X3Uso( GetSX3Cache( 'C7_VALFRE', 'X3_USADO' ) )
	local lPEPNC01  := ExistBlock( 'PEPNC01' )
	local aRetPE    := Nil
	local nX        := 0 as numeric

	if lUsaFrete
		aAdd( aFields, "C7_VALFRE" )
	endif

	// Define as propriedades dos campos da planilha de produtos do carrinho
	For nX := 1 to Len(aFields)

		if aFields[nX] == "QUANT"
			aAdd( aHeaderEx, { "Qtde",; 
							   "QUANT",; 
							   GetSX3Cache("C7_QUANT", 'X3_PICTURE'),; 
							   GetSX3Cache("C7_QUANT", 'X3_TAMANHO' ),;
							   GetSX3Cache("C7_QUANT", 'X3_DECIMAL' ),;
							   /* GetSX3Cache("C7_QUANT",, 'X3_VALID' ) */,;
							   /* GetSX3Cache("C7_QUANT", 'X3_USADO' ) */,;
							   GetSX3Cache("C7_QUANT", 'X3_TIPO' ),;
							   GetSX3Cache("C7_QUANT", 'X3_F3' ),;
							   /* GetSX3Cache("C7_QUANT", 'X3_CONTEXT' ) */ "V",;
							   GetSX3Cache("C7_QUANT", 'X3_CBOX' ),;
							   /* GetSX3Cache("C7_QUANT", 'X3_RELACAO' ) */ } )
		elseif aFields[nX] == "PRECO"
			aAdd( aHeaderEx, { "Prç.Un",; 
							   "PRECO",; 
							   GetSX3Cache("C7_PRECO", 'X3_PICTURE'),; 
							   GetSX3Cache("C7_PRECO", 'X3_TAMANHO' ),;
							   GetSX3Cache("C7_PRECO", 'X3_DECIMAL' ),;
							   /* GetSX3Cache("C7_PRECO",, 'X3_VALID' ) */,;
							   /* GetSX3Cache("C7_PRECO", 'X3_USADO' ) */,;
							   GetSX3Cache("C7_PRECO", 'X3_TIPO' ),;
							   GetSX3Cache("C7_PRECO", 'X3_F3' ),;
							   /* GetSX3Cache("C7_PRECO", 'X3_CONTEXT' ) */ "V",;
							   GetSX3Cache("C7_PRECO", 'X3_CBOX' ),;
							   /* GetSX3Cache("C7_PRECO", 'X3_RELACAO' ) */ } )
		elseif aFields[nX] == 'TOTAL'
			aAdd( aHeaderEx, { "Total",; 
							   "TOTAL",; 
							   GetSX3Cache("C7_TOTAL", 'X3_PICTURE'),; 
							   GetSX3Cache("C7_TOTAL", 'X3_TAMANHO' ),;
							   GetSX3Cache("C7_TOTAL", 'X3_DECIMAL' ),;
							   /* GetSX3Cache("C7_TOTAL",, 'X3_VALID' ) */,;
							   /* GetSX3Cache("C7_TOTAL", 'X3_USADO' ) */,;
							   GetSX3Cache("C7_TOTAL", 'X3_TIPO' ),;
							   GetSX3Cache("C7_TOTAL", 'X3_F3' ),;
							   /* GetSX3Cache("C7_TOTAL", 'X3_CONTEXT' ) */ "V",;
							   GetSX3Cache("C7_TOTAL", 'X3_CBOX' ),;
							   /* GetSX3Cache("C7_TOTAL", 'X3_RELACAO' ) */ } )
		elseif aFields[nX] == 'DINICOM'
			aAdd( aHeaderEx, {"In.Compra","DINICOM","@D",08,0,/*SX3->X3_VALID*/,,"D",,"V",,} )
		elseif aFields[nX] == 'DATPRF'
			aAdd( aHeaderEx, {"Entrega","DATPRF","@D",08,0,/*SX3->X3_VALID*/,,"D",,"V",,} )
		elseif aFields[nX] == 'QTSEGUM'
			aAdd( aHeaderEx, { "Qt.S.UM",; 
							   "QTSEGUM",; 
							   GetSX3Cache("C7_QTSEGUM", 'X3_PICTURE'),; 
							   GetSX3Cache("C7_QTSEGUM", 'X3_TAMANHO' ),;
							   GetSX3Cache("C7_QTSEGUM", 'X3_DECIMAL' ),;
							   /* GetSX3Cache("C7_QTSEGUM",, 'X3_VALID' ) */,;
							   GetSX3Cache("C7_QTSEGUM", 'X3_USADO' ),;
							   GetSX3Cache("C7_QTSEGUM", 'X3_TIPO' ),;
							   GetSX3Cache("C7_QTSEGUM", 'X3_F3' ),;
							   GetSX3Cache("C7_QTSEGUM", 'X3_CONTEXT' ),;
							   GetSX3Cache("C7_QTSEGUM", 'X3_CBOX' ),;
							   GetSX3Cache("C7_QTSEGUM", 'X3_RELACAO' ) } )
		elseif aFields[nX] == 'VALSEGUM'
			aAdd( aHeaderEx, { "Val.S.UM",; 
							   "VALSEGUM",; 
							   GetSX3Cache("C7_TOTAL", 'X3_PICTURE'),; 
							   GetSX3Cache("C7_TOTAL", 'X3_TAMANHO' ),;
							   GetSX3Cache("C7_TOTAL", 'X3_DECIMAL' ),;
							   /* GetSX3Cache("C7_TOTAL",, 'X3_VALID' ) */,;
							   /* GetSX3Cache("C7_TOTAL", 'X3_USADO' ) */,;
							   GetSX3Cache("C7_TOTAL", 'X3_TIPO' ),;
							   GetSX3Cache("C7_TOTAL", 'X3_F3' ),;
							   /* GetSX3Cache("C7_TOTAL", 'X3_CONTEXT' ) */ "V",;
							   GetSX3Cache("C7_TOTAL", 'X3_CBOX' ),;
							   /* GetSX3Cache("C7_TOTAL", 'X3_RELACAO' ) */ } )
		elseif aFields[nX] == 'C7OBSM'
			Aadd( aHeaderEx, { "Obs","C7OBSM", "@BMP", 2, 0, ".F." ,"", "C", "", "V" ,"" , "","","V"})
		else
			aAdd( aHeaderEx, { AllTrim( GetSX3Cache( aFields[nX], 'X3_TITULO' ) ),;
							   GetSX3Cache( aFields[nX], 'X3_CAMPO' ),;
							   GetSX3Cache( aFields[nX], 'X3_PICTURE' ),;
							   GetSX3Cache( aFields[nX], 'X3_TAMANHO' ),;
							   GetSX3Cache( aFields[nX], 'X3_DECIMAL' ),;
							   /* GetSX3Cache( aFields[nX], 'X3_VALID' ) */,;
							   GetSX3Cache( aFields[nX], 'X3_USADO' ),;
							   GetSX3Cache( aFields[nX], 'X3_TIPO' ),;
							   GetSX3Cache( aFields[nX], 'X3_F3' ),;
							   GetSX3Cache( aFields[nX], 'X3_CONTEXT' ),;
							   GetSX3Cache( aFields[nX], 'X3_CBOX' ),;
							   GetSX3Cache( aFields[nX], 'X3_RELACAO' ) } )
		Endif
	Next nX

	if lPEPNC01
		// Ponto de entrada para manutenção do aHeader (permite adicionar ou realizar a manutenção de campos existentes)
		// Este ponto de entrada funciona em conjunto com o PE PEPNC02, usado para popular os dados
		aRetPE := ExecBlock( "PEPNC01", .F., .F., aHeaderEx )
		if ValType( aRetPE ) == 'A' .and. len( aRetPE ) > 0
			aHeaderEx := aClone( aRetPE )

			// Para os campos novos adicionados e ou substituídos, adiciona todos eles ao vetor de campos em que o browse vai permitir alterações
			for nX := 1 to len( aHeaderEx )
				if aScan( aFields, {|x| AllTrim(x) == AllTrim( aHeaderEx[nX][2] ) } ) == 0
					aAdd( aAlter, aHeaderEx[nX][2] )
				endif
			next nX

		endif
	endif
	
return { aHeaderEx, aAlter }

/*/{Protheus.doc} carPos
FUnção para retornar posição de um campo do carrinho de compras de forma dinâmica
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 3/6/2025
@param cField, character, ID do campo
@return numeric, nPos
/*/
static function carPos( cField )
return aScan( aHeaCar, {|x| AllTrim( x[2] ) == AllTrim( cField ) } )

/*/{Protheus.doc} JSSUPPLY
Função para retornar os fornecedores vinculados ao produto de forma que o usuário consiga selecioná-lo para atender a necessidade de compra do produto
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 3/20/2025
@param lForce, logical, indica se deve forçar a seleção de um fornecedor para poder encerrar a tela
@return variadic, xRet
/*/
user function JSSUPPLY( lForce, aData, oBrw )
	
	local xRet     := "" as character
	local cDescri  := "" as character
	local bValid   := {|| !lForce .or. !Empty( xRet ) }
	local bRemove  := {|| updProFor( aData[oBrw:At()][nPosPrd], FORPRO->A5_FORNECE, FORPRO->A5_LOJA, .T. /* lRemover */ ),;
						  oBrowse:Refresh( .T. ),;
						  oBrowse:UpdateBrowse() }
	local aButtons := {{'BTNREMOVE', bRemove, 'Remover vínculo' }} as array
	local bOk      := {||   xRet := iif( !Empty( FORPRO->A5_FORNECE ) .and. !Empty( FORPRO->A5_LOJA ),; 
										FORPRO->A5_FORNECE + FORPRO->A5_LOJA,; 
										Space( TAMSX3('A2_COD')[1] ) + Space( TAMSX3('A2_LOJA')[1] )),; 
								cCodPrF := FORPRO->A5_CODPRF,; 
							iif( !lForce .or. !Empty(xRet),; 
								oDlgFor:End(),; 
								Hlp( "FORNOBRIGAT",;
									 "A seleção de fornecedor é obrigatória",;
									 "Selecione (ou adicione) um fornecedor e pressione o botão Confirmar para prosseguir com o processo de compra" ) ) }
	local bCancel  := {|| oDlgFor:End() }
	local bInit    := {|| EnchoiceBar( oDlgFor, bOk, bCancel, , aButtons ) }
	local oDlgFor  as object
	local aFields  := {} as array
	local aColumns := {} as array
	local oBrowse  as object
	local nX       := 0 as numeric
	local lMPs     := isInCallStack( 'U_JSORDPRD' )
	local cOldFor  := "" as character
	local cCodPrF  := "" as character	// A5_CODPRF do fornecedor selecionado no dialog (capturado ainda com FORPRO posicionado)

	default lForce := .F.
	default aData  := aColPro
	default oBrw   := oBrwPro

	// Preenche com dados do último fornecedor
	cOrdFor := aData[oBrw:At()][nPosFor] + aData[oBrw:At()][nPosLoj]

	// Chega se tem conteúdo no browse de produtos antes de prosseguir
	if len( aData ) == 0 .or. Empty(aData[1][nPosPrd])
		Hlp( 'NOPRODUCT',;
			'Não há produtos em análise para seleção de fornecedores',;
			'Refaça o filtro, clica sobre o produto desejado quando este aparecer na área de análise e tente novamente' )
		restArea( aArea )
		return xRet
	endif

	xRet := aData[oBrw:At()][nPosFor] + aData[oBrw:At()][nPosLoj]
	aFields := { "A5_FORNECE", "A5_LOJA", "A2_NOME", "A5_CODPRF", "D1_VUNIT", "LDTIMEC", "LDTIMEI" }

	for nX := 1 to len( aFields )
		aAdd( aColumns, FWBrwColumn():New() )
		if aFields[nX] == 'LDTIMEC'
			aColumns[len(aColumns)]:SetTitle( 'Lt.Calc.' )
			aColumns[len(aColumns)]:SetData( &("{|| calcLt( '"+ aData[oBrw:At()][nPosPrd] +"', FORPRO->A5_FORNECE, FORPRO->A5_LOJA ) }") )	
			aColumns[len(aColumns)]:SetType( "N" )
			aColumns[len(aColumns)]:SetSize( 4 )
			aColumns[len(aColumns)]:SetAlign( getAlign( "N" ) )
			aColumns[len(aColumns)]:SetPicture( "@E 9,999" )
			aColumns[len(aColumns)]:SetID( aFields[nX] )
		elseif aFields[nX] == 'LDTIMEI'
			aColumns[len(aColumns)]:SetTitle( 'Lt.Infor.' )
			aColumns[len(aColumns)]:SetData( &("{|| "+ aFields[nX] +" }") )
			aColumns[len(aColumns)]:SetType( "N" )
			aColumns[len(aColumns)]:SetSize( 4 )
			aColumns[len(aColumns)]:SetAlign( getAlign( "N" ) )
			aColumns[len(aColumns)]:SetPicture( "@E 9,999" )
			aColumns[len(aColumns)]:SetID( aFields[nX] )
		else
			aColumns[len(aColumns)]:SetTitle( GetSX3Cache( aFields[nX], 'X3_TITULO' ) )
			if aFields[nX] == 'D1_VUNIT'
				aColumns[len(aColumns)]:SetData( &("{|| priceSupplier('"+ aData[oBrw:At()][nPosPrd] +"', FORPRO->A5_FORNECE, FORPRO->A5_LOJA ) }") )
			else
				aColumns[len(aColumns)]:SetData( &("{|| "+ aFields[nX] +" }") )
			endif
			aColumns[len(aColumns)]:SetType( GetSX3Cache( aFields[nX], 'X3_TIPO' ) )
			aColumns[len(aColumns)]:SetSize( GetSX3Cache( aFields[nX], 'X3_TAMANHO' )*0.4 )
			aColumns[len(aColumns)]:SetAlign( getAlign( GetSX3Cache( aFields[nX], 'X3_TIPO' ) ) )
			aColumns[len(aColumns)]:SetPicture( GetSX3Cache( aFields[nX], 'X3_PICTURE' ) )
			aColumns[len(aColumns)]:SetID( aFields[nX] )
		endif
	next nX

	cDescri := AllTrim( aData[oBrw:At()][nPosDes] ) +" - "+ AllTrim( aData[oBrw:At()][nPosPrd] )
	oDlgFor := TDialog():New(0,0,500,900,'Fornecedores de '+ cDescri,,,,,CLR_BLACK,CLR_WHITE,,,.T.)

	oBrowse := FWBrowse():New( oDlgFor )
	oBrowse:SetDataQuery()
	oBrowse:SetAlias( 'FORPRO' )
	oBrowse:SetQuery( querySupplyers( aData, oBrw ) )
	oBrowse:DisableConfig()
	oBrowse:DisableReport()
	oBrowse:SetColumns( aColumns )
	oBrowse:SetDoubleClick( bOk )
	oBrowse:Activate()

	oDlgFor:Activate(,,,.T. /* lCentered */, bValid, , bInit )

	// Quando o Ok for pressionado, atualiza os dados dos campos
	if Empty( SubStr( xRet, 1, TAMSX3('A2_COD')[1] ) ) .or. Empty( SubStr( xRet, TAMSX3('A2_COD')[1]+1, TAMSX3('A2_LOJA')[1] ) )
		
		hlp( 'INVALIDSUPPLYER',;
			 'Fornecedor inválido! O registro selecionado será ignorado!',;
			 'Utilize a busca de fornecedor (F4) e selecione um registro com código e loja válidos' )
	    xRet := Space( TAMSX3('A2_COD')[1] ) + Space( TAMSX3('A2_LOJA')[1] )

	endif

	// Quando o fornecedor selecionado for diferente do fornecedor que estava no registro
	if xRet != aData[oBrw:At()][nPosFor] + aData[oBrw:At()][nPosLoj]

		aData[oBrw:At()][nPosFor] := SubStr( xRet, 1, TAMSX3('A2_COD')[1] )
		aData[oBrw:At()][nPosLoj] := SubStr( xRet, TAMSX3('A2_COD')[1]+1, TAMSX3('A2_LOJA')[1] )
		aData[oBrw:At()][nPosCPF] := cCodPrF

		// Atualiza quantidade de registros para o fornecedor
		checkForn( SubStr( cOldFor, 01, TAMSX3('A2_COD')[1] ), SubStr( cOldFor, TAMSX3('A2_COD')[1]+1, TAMSX3('A2_LOJA')[1] ) )
		checkForn( aData[oBrw:At()][nPosFor], aData[oBrw:At()][nPosLoj] )
		oBrwFor:Refresh()
		oBrwFor:UpdateBrowse()

		if ! lMPs		// Atualiza os dados do vetor de produtos por filial apenas quando estiver na tela principal
			for nX := 1 to len( _aProdFil )
				if _aProdFil[nX][nPosPrd] == aData[oBrw:At()][nPosPrd] 
					_aProdFil[nX][nPosFor] := aData[oBrw:At()][nPosFor] 
					_aProdFil[nX][nPosLoj] := aData[oBrw:At()][nPosLoj] 
					_aProdFil[nX][nPosCPF] := aData[oBrw:At()][nPosCPF] 
				endif
			next nX
			aFullPro[aScan( aFullPro, {|x| x[nPosPrd] == aData[oBrw:At()][nPosPrd] } )] := aClone( aData[oBrw:At()] )
		endif

		// Quando usuário não alterou o preço negociado, atualiza o conteúdo do campo do preço conforme tabela de preço do novo fornecedor ou preço historico do novo fornecedor
		if aData[oBrw:nAt][nPosUlt] == aData[obrw:nAt][nPosNeg]

			aData[oBrw:nAt][nPosUlt] := priceSupplier( aData[ oBrw:nAt ][ nPosPrd ], aData[oBrw:nAt][nPosFor], aData[oBrw:nAt][nPosLoj] )
			aData[oBrw:nAt][nPosNeg] := aData[oBrw:nAt][nPosUlt]
			aData[oBrw:nAt][nPosLdT] := calcLt( aData[oBrw:nAt][nPosPrd], aData[oBrw:nAt][nPosFor], aData[oBrw:nAt][nPosLoj] )

			if ! lMPs

				// Ajusta também o vetor de backup para que, em caso de restauração, a informação esteja atualizada
				aFullPro[ aScan( aFullPro, {|x| x[nPosPrd] == aData[ oBrw:nAt ][ nPosPrd ] } ) ] := aClone( aData[ oBrw:nAt ] )
				// Se o produto já estiver no carrinho de compras, ajusta o valor também no carrinho
				if aScan( aCarCom, {|x| AllTrim( x[carPos('C7_PRODUTO')] ) == AllTrim( aData[ oBrw:nAt ][ nPosPrd ] ) } ) > 0
					aCarCom[ aScan( aCarCom, {|x| AllTrim( x[carPos('C7_PRODUTO')] ) == AllTrim( aData[ oBrw:nAt ][ nPosPrd ] ) } ) ][ carPos('PRECO') ] := aData[obrw:nAt][nPosNeg]
					aCarCom[ aScan( aCarCom, {|x| AllTrim( x[carPos('C7_PRODUTO')] ) == AllTrim( aData[ oBrw:nAt ][ nPosPrd ] ) } ) ][ carPos('TOTAL') ] := aData[oBrw:At()][nPosNec] * aData[oBrw:nAt][nPosNeg]
				endif
				// Dados do novo fornecedor em todas as filiais do produto e preço nas linhas do produto no carrinho, com o total
				// pela quantidade de cada linha (inclusive a linha única da entrega centralizada - MV_X_PNC23)
				aEval( idxProd( aData[oBrw:nAt][nPosPrd] ), {|x| _aProdFil[x][nPosNeg] := aData[oBrw:nAt][nPosNeg], _aProdFil[x][nPosUlt] := aData[oBrw:nAt][nPosUlt], _aProdFil[x][nPosLdT] := aData[oBrw:nAt][nPosLdT] } )
				carPrc( aData[oBrw:nAt][nPosPrd], aData[oBrw:nAt][nPosNeg] )

			endif
		
		endif

		oBrw:UpdateBrowse()
	endif

return xRet

/*/{Protheus.doc} querySupplyers
Função para montar query para leitura dos fornecedores x produto
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 3/20/2025
@return character, cQuery
/*/
static function querySupplyers( aData, oBrw )

	local cQuery   := "" as character
	local cFornSm0 := montaSM0() as character

	default aData := aColPro
	default oBrw  := oBrwPro

	cQuery := "SELECT A5_FORNECE, A5_LOJA, A2.A2_NOME, A5_CODPRF, 0 D1_VUNIT, 0 LDTIMEC, "
	if SA2->( FieldPos( 'A2_X_LTIME' ) ) > 0
		cQuery += " A2_X_LTIME LDTIMEI "
	else
		cQuery += "0 AS A2_X_LTIME LDTIMEI "
	endif
	cQuery += "FROM "+ RetSqlName( 'SA5' ) +" A5 "
	
	cQuery += "INNER JOIN "+ RetSqlName( 'SA2' ) +" A2 "
	cQuery += " ON A2.A2_FILIAL  = '"+ FWxFilial( 'SA2' ) +"' "
	cQuery += "AND A2.A2_COD     = A5.A5_FORNECE "
	cQuery += "AND A2.A2_LOJA    = A5.A5_LOJA "
	cQuery += "AND A2.A2_MSBLQL  <> '1' "		// Desconsidera fornecedores inativos
	cQuery += "AND A2.D_E_L_E_T_ = ' ' "

	cQuery += "WHERE A5.A5_FILIAL = '"+ FWxFilial( 'SA5' ) +"' "
	cQuery += "  AND A5.A5_PRODUTO = '"+ aData[oBrw:At()][nPosPrd] +"' "
	if ! Empty( cFornSm0 )
		cQuery += "  AND A5.A5_FORNECE NOT IN ( "+ cFornSm0 +" ) "	// Desconsidera fornecedores que sejam empresas do mesmo grupo econômico
	endif
	cQuery += "  AND A5.D_E_L_E_T_ = ' ' "

return cQuery

/*/{Protheus.doc} headerSD1
Retorna cabeçalho dos campos da tabela SD1 conforme dicionário de dados
@type function
@version 12.1.2410
@author Jean Carlos Pandolfo Saggin
@since 7/16/2025
@return array, aHeader
/*/
static function headerSD1()

	local aHeader    := {} as array
	local aSD1Struct := SD1->( DBStruct() )
	local nX         := 0 as numeric

	for nX := 1 to len( aSD1Struct )
		If X3USO( GetSX3Cache( aSD1Struct[nX][1], "X3_USADO") )
			aadd(aHeader,{ GetSX3Cache(aSD1Struct[nX][1], 'X3_TITULO'),;
							aSD1Struct[nX][1],;
							GetSX3Cache( aSD1Struct[nX][1], "X3_PICTURE" ),;
							GetSX3Cache( aSD1Struct[nX][1], "X3_TAMANHO" ),;
							GetSX3Cache( aSD1Struct[nX][1], "X3_DECIMAL" ),;
							GetSX3Cache( aSD1Struct[nX][1], "X3_VALID" ),;
							GetSX3Cache( aSD1Struct[nX][1], "X3_USADO" ),;
							GetSX3Cache( aSD1Struct[nX][1], "X3_TIPO" ),;
							GetSX3Cache( aSD1Struct[nX][1], "X3_F3" ),;
							GetSX3Cache( aSD1Struct[nX][1], "X3_CONTEXT" ) })
		EndIf
	next nX

return aHeader

/*/{Protheus.doc} getCols
Função para ler e armazenar no aCols, os dados do documento que está sendo analisado no processo de formação de preços
@type function
@version 12.1.2410
@author Jean Carlos Pandolfo Saggin
@since 7/16/2025
@param cDoc, character, Documento
@param cSerie, character, Série
@param cFornece, character, Fornecedor
@param cLoja, character, Loja
@param cTipo, character, Tipo
@return array, aCols
/*/
static function getCols( cFil, cDoc, cSerie, cFornece, cLoja, cTipo )
	
	local aCols := {} as array
	local nX    := 0 as numeric
	local aLine := {} as array

	DBSelectArea( 'SD1' )
	SD1->( DBSetOrder( 1 ) )
	If DBSeek( cFil + cDoc + cSerie + cFornece + cLoja )
		while ! SD1->( EOF() ) .and. SD1->D1_FILIAL + SD1->D1_DOC + SD1->D1_SERIE + SD1->D1_FORNECE + SD1->D1_LOJA == ;
			cFil + cDoc + cSerie + cFornece + cLoja
			// Considera apenas notas do tipo recebido via parâmetro
			if SD1->D1_TIPO == cTipo
				for nX := 1 to len( aHeader )
					aAdd( aLine, SD1->( FieldGet( FieldPos( aHeader[nX][2] ) ) ) )
				next nX
				aAdd( aCols, aClone( aLine ) )
				aLine := {}
			endif
			SD1->( DBSkip() )
		end
	endif
return aCols

/*/{Protheus.doc} d1Pos
Retorna posição do campo no vetor aHeader da tabela SD1
@type function
@version 12.1.2410
@author Jean Carlos Pandolfo Saggin
@since 7/16/2025
@param cField, character, ID do campo
@return numeric, nPos
/*/
static function d1Pos( cField )
return aScan( aHeader, {|x| AllTrim( cField ) == AllTrim(x[2]) } )

/*/{Protheus.doc} viewKardex
Função de visualização do kardex do produto usando função padrão
@type function
@version 12.1.2410
@author Jean Carlos Pandolfo Saggin
@since 06/06/2025
/*/
static function viewKardex( cProduto )
	local aArea    := getArea()
    
	private cCadastro := "Kardex do Produto"
	private aRotina   := {}
	PRIVATE lCusUnif  := A330CusFil()
	PRIVATE cFiltro   := ""

	DBSelectArea( 'SB1' )
	SB1->( DBSetOrder( 1 ) )
	if SB1->( DBSeek( FWxFilial( 'SB1' ) + cProduto ) )
		// Se o custo for unificado por empresa, ajusta pergunta antes de prosseguir
		If lCusUnif
			MTC030CUnf()
		EndIf
		if Pergunte( "MTC030", .T. )
			MC030Con()
		endif
	endif

	restArea( aArea )
return nil

/*/{Protheus.doc} loadSaved
Função para carregar dados do Json salvo ref. à análise já realizada pelo o cliente
@type function
@version 12.1.2410
@author Jean Carlos Pandolfo Saggin
@since 18/09/2025
@param cPart, character, string literal para indicar qual parte do arquivo se deseja restaurar
@return array, aSaved
/*/
static function loadSaved( cPart )

	local aSaved := {} as array
	local oFile  := FWFileReader():New( U_JSPATHSV() )
	local nPar   := 0 as numeric
	local nX     := 0 as numeric
	local nY	 := 0 as numeric

	if oFile:Open()
		// Caso o objeto ainda não tenha sido instanciado, cria uma nova instância do mesmo
		if ValType( oRestore ) != 'J'
			oRestore := JsonObject():New()
		endif
		oRestore:FromJson( oFile:FullRead() )
		if cPart == 'filters'
			if oRestore:hasProperty( 'filters' )
				nPar++
				while oRestore['filters']:hasProperty( 'nPar'+ cValToChar( nPar ) )
					aAdd( aSaved, restData(oRestore['filters'][ 'nPar'+ cValToChar( nPar ) ]))
					nPar++
				end
			endif
		elseif cPart == 'carrinho'
			if oRestore:hasProperty( 'carrinho' )
				for nX := 1 to len( oRestore['carrinho'] )
					aAdd( aSaved, {} )
					for nY := 1 to len( aHeaCar )
						aAdd( aSaved[len(aSaved)], restData(oRestore['carrinho'][nX][ aHeaCar[nY][2] ], aHeaCar[nY][8], aHeaCar[nY][4] ))
					next nY
					aAdd( aSaved[len(aSaved)], .F. )
				next nX
			endif
		elseif cPart == 'carrinho_filial'
			if oRestore:hasProperty( 'carrinho_filial' )
				for nX := 1 to len( oRestore['carrinho_filial'] )
					aAdd( aSaved, {} )
					for nY := 1 to len( aHeaCar )
						aAdd( aSaved[len(aSaved)], restData(oRestore['carrinho_filial'][nX][ aHeaCar[nY][2] ], aHeaCar[nY][8], aHeaCar[nY][4] ))
					next nY
					aAdd( aSaved[len(aSaved)], .F. )
					aAdd( aSaved[len(aSaved)], restData(oRestore['carrinho_filial'][nX]['FILIAL'], 'C', len(cFilAnt) ) ) // Adiciona filial ao final do vetor
				next nX
			endif
		elseif cPart == 'filtro_ia'		// Texto e expressão do filtro por IA (MV_X_PNC21)
			if oRestore:hasProperty( 'filtro_ia' )
				aAdd( aSaved, txtRest( oRestore['filtro_ia']['texto'] ) )
				aAdd( aSaved, txtRest( oRestore['filtro_ia']['where'] ) )
			endif
		elseif cPart == 'rotulos'		// Filtro por rótulos { lTodos, aIDs, lSemRotulo }
			if oRestore:hasProperty( 'rotulos' )
				aSaved := { oRestore['rotulos']['todos'], oRestore['rotulos']['ids'], oRestore['rotulos']['sem'] }
			endif
		elseif cPart == 'filiais'
			if oRestore:hasProperty( 'filiais' )
				for nX := 1 to len( oRestore['filiais'] )
					aAdd( aSaved, restData(oRestore['filiais'][nX], 'C', len( cFilAnt ) ) )
				next nX
			endif
		endif
		oFile:Close()
	endif

return aSaved

/*/{Protheus.doc} restData
Função para restaurar tipagem de dados para evitar falhas de processamento quando tentamos utilizar os dados recuperados
@type function
@version 12.1.2410
@author Jean Carlos Pandolfo Saggin
@since 19/09/2025
@param xData, variant, dado a ser restaurado
@param cType, character, tipo do dado necessário para retorno
@return variadic, xRet
/*/
static function restData( xData, cType, nSize )
	
	local xRet
	
	default cType := ValType( xData )
	default nSize := iif( cType == 'C', len( xData ), 0 )

	if cType == 'C'							// Quando character
	
		if xData $ 'true|false'
			xRet := xData == 'true'
		else
			xRet := PADR(DecodeUTF8( xData ), nSize, ' ' )		// quando charactere, converte de UTF8 para o formato do sistema
		endif
	
	elseif cType == 'D'						// Data
		xRet := StoD( StrTran( SubStr( xData, 01, 10 ), '-', '' ) )
	
	elseif cType == 'L'						// Lógico
		xRet := xData == 'true'
	else
		xRet := xData
	endif
return xRet

/*/{Protheus.doc} rotProd
Abre a tela de rótulos (U_JSROTULO) para o produto posicionado na grid (Outras Ações, F7 ou duplo clique numa
coluna de rótulo) e, ao fechar, recarrega os rótulos de toda a grid - nomes e cores podem ter mudado para
outros produtos também
@type function
@version 25.0001
@author Jean Carlos Pandolfo Saggin
@since 16/10/2026
/*/
static function rotProd()

	local cFilBkp  := cFilAnt as character
	local cFilVinc := "" as character
	local nLinha   := 0  as numeric

	if len( aColPro ) > 0 .and. oBrwPro:nAt > 0
		// Evita reabrir a tela pelo atalho enquanto ela estiver aberta
		SetKey( VK_F7, {|| Nil } )
		nLinha := oBrwPro:nAt

		// Filial do vínculo: compartilhamento do SB1 da filial analisada (com várias filiais, a filial logada)
		if len( _aFil ) == 1
			cFilAnt := _aFil[1]
		endif
		cFilVinc := FWxFilial( 'SB1' )
		cFilAnt  := cFilBkp

		U_JSROTULO( aColPro[nLinha][nPosPrd], aColPro[nLinha][nPosDes], cFilVinc )

		rotLoad()
		oBrwPro:UpdateBrowse()
		oBrwPro:GoTo( nLinha, .T. /* lRefresh */ )
		SetKey( VK_F7, {|| rotProd() } )
	endif

return Nil

/*/{Protheus.doc} rotLoad
Carrega o mapa de rótulos por produto (cores, na ordem de criação dos rótulos) das filiais analisadas, usado
pelas colunas de status de rótulo da grid principal
@type function
@version 25.0001
@author Jean Carlos Pandolfo Saggin
@since 21/10/2026
/*/
static function rotLoad()

	if rotQtdCol() > 0
		if ValType( oRotMap ) == 'J'
			FreeObj( oRotMap )
		endif
		oRotMap := U_JSROTPRD( rotFilSB1() )
	endif

return Nil

/*/{Protheus.doc} rotCor
Imagem da legenda do N-ésimo rótulo do produto da linha em exibição na grid principal. Se o produto tiver
menos rótulos que colunas, a posição recebe uma imagem em branco (exibe apenas o que couber)
@type function
@version 25.0001
@author Jean Carlos Pandolfo Saggin
@since 21/10/2026
@param nIdx, numeric, posição do rótulo (coluna de rótulo 1..N)
@return character, cCor
/*/
static function rotCor( nIdx )

	local cCor   := "white.bmp" as character
	local cProd  := "" as character
	local aCores := {} as array

	if ValType( oRotMap ) == 'J' .and. oBrwPro:nAt > 0 .and. oBrwPro:nAt <= len( aColPro )
		cProd := AllTrim( aColPro[oBrwPro:nAt][nPosPrd] )
		if oRotMap:hasProperty( cProd )
			aCores := oRotMap[cProd]
			if nIdx <= len( aCores )
				cCor := aCores[nIdx]
			endif
		endif
	endif

return cCor

/*/{Protheus.doc} rotQtdCol
Quantidade de colunas de rótulos da grid principal (MV_X_PNC22: 0 = não exibe; máximo 10), apenas quando as
tabelas de rótulos já existem no ambiente
@type function
@version 25.0001
@author Jean Carlos Pandolfo Saggin
@since 21/10/2026
@return numeric, nQtd
/*/
static function rotQtdCol()

	local nQtd := SuperGetMv( 'MV_X_PNC22',, 3 )

	if ValType( nQtd ) != 'N' .or. ! TCCanOpen( "PNC_LABEL_PROD_"+ cEmpAnt )
		nQtd := 0
	endif

return Min( Max( Int( nQtd ), 0 ), 10 )

/*/{Protheus.doc} rotFilSB1
Filiais do SB1 (FWxFilial('SB1')) das filiais selecionadas na análise, sem repetição - os vínculos de
rótulos seguem o compartilhamento do cadastro de produtos
@type function
@version 25.0001
@author Jean Carlos Pandolfo Saggin
@since 16/10/2026
@return array, aFilSB1
/*/
static function rotFilSB1()

	local aFilSB1 := {} as array
	local cFilBkp := cFilAnt as character
	local nX      := 0  as numeric

	for nX := 1 to len( _aFil )
		cFilAnt := _aFil[nX]
		if aScan( aFilSB1, {|x| x == FWxFilial( 'SB1' ) } ) == 0
			aAdd( aFilSB1, FWxFilial( 'SB1' ) )
		endif
	next nX
	cFilAnt := cFilBkp

	if len( aFilSB1 ) == 0
		aAdd( aFilSB1, FWxFilial( 'SB1' ) )
	endif

return aFilSB1

/*/{Protheus.doc} rotFiltro
Seleção dos rótulos a considerar na análise (botão Rótulos da tela de filtro). A primeira linha representa os
produtos sem nenhum rótulo; com tudo marcado (padrão) não há filtro, inclusive para rótulos criados depois
@type function
@version 25.0001
@author Jean Carlos Pandolfo Saggin
@since 16/10/2026
@param aSel, array, filtro atual { lTodos, aIDs, lSemRotulo }
@return array, aNovo - filtro escolhido (o atual, quando cancelado)
/*/
static function rotFiltro( aSel )

	local aRotulos := U_JSROTLIS() as array
	local aBrwRot  := {} as array
	local aNovo    := aClone( aSel ) as array
	local aColumns := {} as array
	local aButtons := {} as array
	local oDlgRot  as object
	local oBrwRot  as object
	local lOk      := .F. as logical
	local lMarca   := .F. as logical
	local nX       := 0  as numeric
	local bOk      := {|| lOk := .T., oDlgRot:End() }
	local bCancel  := {|| oDlgRot:End() }
	local bInit    := {|| EnchoiceBar( oDlgRot, bOk, bCancel,, @aButtons ) }

	if len( aRotulos ) == 0
		hlp( 'ROTULOS', 'Nenhum rótulo cadastrado.', 'Cadastre rótulos pela opção "Rótulos do Produto (F7)" em Outras Ações.' )
		return aSel
	endif

	aAdd( aBrwRot, { aSel[1] .or. aSel[3], 0, '(Produtos sem rótulo)', "white.bmp" } )
	for nX := 1 to len( aRotulos )
		aAdd( aBrwRot, { aSel[1] .or. aScan( aSel[2], aRotulos[nX][1] ) > 0, aRotulos[nX][1], aRotulos[nX][2], aRotulos[nX][4] } )
	next nX

	aAdd( aColumns, FWBrwColumn():New() )
	aColumns[len(aColumns)]:SetTitle( 'Rótulo' )
	aColumns[len(aColumns)]:SetSize( 30 )
	aColumns[len(aColumns)]:SetType( 'C' )
	aColumns[len(aColumns)]:SetPicture( '@x' )
	aColumns[len(aColumns)]:SetData( {|| aBrwRot[oBrwRot:nAt][3] } )

	oDlgRot := TDialog():New( 0, 0, 400, 450, 'Filtro por Rótulos',,,,,CLR_BLACK,CLR_WHITE,,,.T.)
	oDlgRot:lEscClose := .T.
	oBrwRot := FWBrowse():New( oDlgRot )
	oBrwRot:SetDataArray()
	oBrwRot:SetArray( aBrwRot )
	oBrwRot:DisableConfig()
	oBrwRot:DisableReport()
	oBrwRot:AddMarkColumns( {|oBrw| rotMarca( aBrwRot[oBrw:nAt][1] ) },;
							 {|oBrw| aBrwRot[oBrw:nAt][1] := ! aBrwRot[oBrw:nAt][1] },;
							 {|oBrw| lMarca := ! aBrwRot[1][1], aEval( aBrwRot, {|x| x[1] := lMarca } ), oBrw:UpdateBrowse() } )
	oBrwRot:AddStatusColumn( {|| aBrwRot[oBrwRot:nAt][4] }, Nil )
	oBrwRot:SetColumns( aColumns )
	oBrwRot:GetColumn( 2 ):SetSize( ROT_LARG )		// Coluna da imagem do rótulo (após a marcação)
	oBrwRot:Activate()

	oDlgRot:Activate(,,,.T., {|| .T. },, bInit )

	if lOk
		aNovo := { .F., {}, aBrwRot[1][1] }
		for nX := 2 to len( aBrwRot )
			if aBrwRot[nX][1]
				aAdd( aNovo[2], aBrwRot[nX][2] )
			endif
		next nX
		// Tudo marcado = sem filtro (inclui rótulos que venham a ser criados depois)
		aNovo[1] := aNovo[3] .and. len( aNovo[2] ) == len( aBrwRot ) - 1
	endif

return aNovo

/*/{Protheus.doc} rotMarca
Imagem da coluna de marcação da seleção de rótulos
@type function
@version 25.0001
@author Jean Carlos Pandolfo Saggin
@since 16/10/2026
@param lMarcado, logical, indica se a linha está marcada
@return character, cImagem
/*/
static function rotMarca( lMarcado )

	local cImagem := 'LBNO' as character

	if lMarcado
		cImagem := 'LBOK'
	endif

return cImagem

/*/{Protheus.doc} txtRest
Restaura um texto gravado no Json de restauração (UTF-8 -> padrão do sistema), sem ajuste de tamanho
@type function
@version 1.0
@author Jean Carlos Pandolfo Saggin
@since 26/09/2026
@param xData, variant, conteúdo lido do Json
@return character, cRet
/*/
static function txtRest( xData )

	local cRet := "" as character
	local xDec

	if ValType( xData ) == 'C'
		xDec := DecodeUTF8( xData )
		if ValType( xDec ) == 'C'
			cRet := xDec
		else
			cRet := xData
		endif
	endif

return cRet

/*/{Protheus.doc} saveData
Função responsável pelo salvamento dos dados no Json de restauração do processo
@type function
@version 12.1.2410
@author Jean Carlos Pandolfo Saggin
@since 18/09/2025
@param cPart, character, indica o bloco do Json que deverá ser populado
@param aData, array, vetor de dados a serem salvos no bloco
@return logical, lSuccess
/*/
static function saveData( cPart, aData, aHeader, lFlush )
	
	local lSuccess := .T. as logical
	local nPar     := 0 as numeric
	local nX       := 0 as numeric
	local nY       := 0 as numeric
	local aLines   := {} as array
	local cResult  as character
	local oFilters as object
	local oFilIA   as object
	local oFilRot  as object

	default cPart   := ""
	default aHeader := {}
	// lFlush=.F.: atualiza oRestore em memoria mas adia a gravacao em disco (toJsonFile) para uma
	// chamada seguinte - usado quando 'carrinho' e 'carrinho_filial' sao salvos em sequencia pela
	// mesma alteracao, evitando 2 gravacoes completas em disco (I/O sincrono) para 1 unica mudanca
	default lFlush  := .T.

	// Verifica se o salvamento está habilitado nas configurações
	if ! aConfig[29] == 'S' .or. isInCallStack( 'U_GMINDPRO' )
		Return lSuccess
	endif

	// Inicializa objeto para restauração de dados
	if ValType( oRestore ) != 'J'
		oRestore := JsonObject():New()
	endif

	if cPart == 'filters'		// Adiciona filtros ao Json
		oFilters := JsonObject():New()
		aEval( aData, {|x| nPar++ , oFilters['nPar'+cValToChar(nPar)] := convData(x) } )
		oRestore['filters'] := oFilters
		FreeObj( oFilters )
	elseif cPart == 'filtro_ia' .and. Type( 'cAIWhere' ) == 'C'	// Texto e expressão do filtro por IA (MV_X_PNC21)
		oFilIA := JsonObject():New()
		oFilIA['texto'] := convData( cAITexto )
		oFilIA['where'] := convData( cAIWhere )
		oRestore['filtro_ia'] := oFilIA
	elseif cPart == 'rotulos' .and. Type( 'aFilRot' ) == 'A'	// Filtro por rótulos { lTodos, aIDs, lSemRotulo }
		oFilRot := JsonObject():New()
		oFilRot['todos'] := aFilRot[1]
		oFilRot['ids']   := aFilRot[2]
		oFilRot['sem']   := aFilRot[3]
		oRestore['rotulos'] := oFilRot
	elseif cPart == 'carrinho' .or. cPart == 'carrinho_filial'	// Adiciona produtos do carrinho ao Json
		if len( aData ) > 0
			aLines := {}
			for nX := 1 to len( aData )
				aAdd( aLines, JsonObject():New() )
				for nY := 1 to len( aHeader )
					aLines[len(aLines)][aHeader[nY][2]] := convData(aData[nX][nY])
				next nY
				// Quando grava carrinho por filial, add um campo para comportar os dados da filial no vetor
				if cPart == 'carrinho_filial'
					aLines[len(aLines)]['FILIAL'] := convData(aData[nX][len(aData[nX])])
				endif
			next nX
			oRestore[cPart] := aLines
			aLines := {}
		else
			oRestore[cPart] := {}
		endif
	endif
	// Sempre salva posição das filiais

	if lFlush
		oRestore['filiais'] := _aFil
		cResult  := oRestore:toJsonFile( U_JSPATHSV() )
		lSuccess := ValType( cResult ) != 'C'
		if ! lSuccess
			hlp( 'NO_SAVE',;
				 'Não foi possível salvar os dados do processo em andamento no arquivo de restauração',;
				 'Falha: '+ cResult )
		endif
	endif
return lSuccess

/*/{Protheus.doc} convData
Função para converter os dados para o formato aceito pelo JsonObject
@type function
@version 12.1.2410
@author Jean Carlos Pandolfo Saggin
@since 19/09/2025
@param xData, variant, dado a ser convertido para o formato exigido pelo jsonObject
@return variant, xRet
/*/
static function convData( xData )    
    
    local xRet

    if valType( xData ) == 'D'
        if ! Empty( xData )
            xRet := StrTran( FWTimeStamp( 3, xData, '00:00:00' ), 'T', ' ' )
        else
            xRet := Nil
        endif
    elseif valType( xData ) == 'L'
        xRet := iif( xData, 'true', 'false' )
    elseif valType( xData ) == 'C'
        xRet := EncodeUTF8( xData )        // quando charactere, remove os espaços e converte em UTF8 no formato cp1252
    else
        xRet := xData
    endif

return xRet

/*/{Protheus.doc} checkZB3
Função para remoção de registros em duplicidade para um mesmo produto em uma mesma data
@type function
@version 12.1.2410
@author Jean Carlos Pandolfo Saggin
@since 02/12/2025
@param dLast, date, última data de execução
/*/
static function checkZB3( dLast )
	
	local cQuery := "" as character
	local cAlias := "" as character
	local nQuant := 0 as numeric

	// Comando para identificar registros duplicados por produto, filial e data
	cQuery := "SELECT "+ "FILIAL FILIAL, "+ "DTREF DTREF, "+ "PROD PRODUTO, MAX( R_E_C_N_O_ ) RECSAVE FROM "+ cZB3 +" "
	cQuery += "WHERE "+ "FILIAL = '"+ cFilAnt +"' "
	cQuery += "  AND "+ "DTREF   = '"+ DtoS( dLast ) +"' "
	cQuery += "  AND D_E_L_E_T_ = ' ' "
	cQuery += "GROUP BY "+ "FILIAL, "+ "DTREF, "+ "PROD "
	cQuery += "HAVING COUNT(*) > 1"

	cAlias := MpSysOpenQuery( cQuery )
	Count to nQuant

	ProcRegua( nQuant )
	( cAlias )->( DBGoTop() )

	DBSelectArea( cAlias )
	While ! ( cAlias )->( EOF() )
		IncProc( 'Simplificando análise para o produto '+ AllTrim( RetField( 'SB1', 1, FWxFilial( 'SB1' ) + ( cAlias )->PRODUTO, 'B1_DESC' ) ) +'...' )
		
		// Monta query para deleção de registros falhos
		cQuery := "DELETE FROM "+ cZB3 +" "
		cQuery += "WHERE "+ "FILIAL = '"+ cFilAnt +"' "
		cQuery += "  AND "+ "DTREF   = '"+ DtoS( dLast ) +"' "
		cQuery += "  AND "+ "PROD   = '"+ ( cAlias )->PRODUTO +"' "
		cQuery += "  AND R_E_C_N_O_ <> "+ cValToChar( ( cAlias )->RECSAVE ) +" "

		if TCSqlExec( cQuery ) < 0
			hlp( 'NO_DELETE_ZB3',;
				 'Não foi possível remover registros duplicados da tabela '+ cZB3,;
				 TcSqlError() )
		endif
		
		( cAlias )->( DBSkip() )
	end
	( cAlias )->( DBCloseArea() )

return Nil

/*/{Protheus.doc} priceCheck
Função de atualização do preço de vendas do produto no painel de compras sempre que houver alteração na tela de formação
@type function
@version 12.1.2510
@author Jean Carlos Pandolfo Saggin
@since 04/02/2026
@param cProduct, character, Código do produto
@return numeric, nPrice
/*/
static function priceCheck( cProduct )
	
	local cTabPrc  := PADR(SuperGetMV( 'MV_TABPAD',,Space(TAMSX3('DA1_CODTAB')[1]) ), TAMSX3('DA0_CODTAB')[1], ' ')
	local nPrice   := 0 as numeric
	local cPEPNC06 := "" as character
	local cPrdPrc  := cProduct
	local nAux     := 0 as numeric
	local LPEPNC06 := ExistBlock( 'PEPNC06' )
	local nX       := 0 as numeric

	if lPEPNC06
		cPEPNC06 := ExecBlock( "PEPNC06", .F., .F., cProduct )
		if valType( cPEPNC06 ) == 'C' .and. ! Empty( cPEPNC06 )
			cPrdPrc := cPEPNC06
		endif
	endif
	
	if ! Empty( cTabPrc )
		nPrice := RetField( 'DA1', 1, FWxFilial( 'DA1' ) + cTabPrc + cPrdPrc, 'DA1_PRCVEN' )
		
		//Ajusta vetor geral do produto
		aColPro[oBrwPro:nAt][nPosPVe] := nPrice
		
		// Ajusta também vetor de produto por filial
		for nX := 1 to len( _aFil )
			nAux := aScan(_aProdFil,{|x| x[nPosPrd] == aColPro[ oBrwPro:nAt ][ nPosPrd ] .and. x[len(x)] == _aFil[nX] })
			if nAux > 0
				_aProdFil[ nAux ][nPosPVe] := nPrice
			endif
		next nX

	endif

return nPrice

/*/{Protheus.doc} colSize
Função para retornar percentual para cada janela superior do SmartSupply
@type function
@version 12.1.2510
@author Jean Carlos Pandolfo Saggin
@since 10/05/2026
@param nPer, numeric, percentual informado para cálculo do tamanho da coluna
@param nSize, numeric, tamanho em pixel necessário para o componente
@param lStatic, logical, indica se o tamanho em pixel enviado no parâmetro anterior deve ser estático
@return numeric, nPercent
/*/
static function colSize( nPer, nSize, lStatic )

	local nPercent := nPer
	local aSize    := MsAdvSize()
	local nHor     := aSize[5]/2

	if lStatic .and. nSize > 0
		nPercent := Round(( nSize / nHor ) * 100,0)
	endif

return nPercent

/*/{Protheus.doc} JSCALCMP
Função genérica para permitir a chamada do fLoadInf a partir de outros fontes do projeto
@type function
@version 12.1.2510
@author Jean Carlos Pandolfo Saggin
@since 13/05/2026
@param aMPs, array, vetor de MPs a serem analisadas
@return array, aReturn
/*/
user function JSCALCMP( aMPs, lAll )
	local aReturn := {} as array
	default lAll := .T.
	Processa( {|lEnd| aReturn := fLoadInf( aMPs, lAll, @lEnd ) }, 'Aguarde!','Calculando demanda das MPs...', .T. )			
return aReturn

/*/{Protheus.doc} checkForn
Função de atualização do grid de fornecedores para adequar as quantidades do carrinho e adicionar/remover fornecedor automaticamente a medida que os produtos seão selecionados ou desselecionados
@type function
@version 12.1.2510
@author Jean Carlos Pandolfo Saggin
@since 14/05/2026
@param cFornece, character, Código do fornecedor
@param cLoja, character, Loja do fornecedor
/*/
static function checkForn( cFornece, cLoja )
	
	local lFound := .F. as logical
	local nCount := 0 as numeric
	
	// Soma quantidade de itens no carrinho para o fornecedor
	aEval( aCarCom, {|x| nCount += iif( x[carPos('C7_FORNECE')] + x[carPos('C7_LOJA')] == cFornece + cLoja, 1, 0 ) } )

	DBSelectArea( 'FORTMP' )
	FORTMP->( DBSetOrder( 2 ) )

	lFound := FORTMP->( DBSeek( cFornece + cLoja ) )
	
	if lFound .and. nCount == 0
		RecLock( 'FORTMP', .F. )
		FORTMP->( DBDelete() )
		FORTMP->( MsUnlock() )
	elseif nCount > 0
		RecLock( 'FORTMP', !lFound )
		// Quando o carrinho estiver vazio, elimina o fornecedor do grid
		if !lFound 
			FORTMP->A2_COD      := cFornece
			FORTMP->A2_LOJA     := cLoja
			FORTMP->LEADTIME    := calcLt( Nil, cFornece, cLoja )
			
			DBSelectArea( 'SA2' )
			SA2->( DBSetOrder( 1 ) )
			if SA2->( DBSeek( FWxFilial( 'SA2' ) + cFornece + cLoja ) )
				FORTMP->A2_NOME     := SA2->A2_NOME
				FORTMP->A2_NREDUZ   := SA2->A2_NREDUZ
				FORTMP->A2_EMAIL    := SA2->A2_EMAIL
				FORTMP->A2_X_LTIME  := SA2->A2_X_LTIME
			endif
		
		endif
		FORTMP->ITEMS := nCount
		FORTMP->( MsUnlock() )
	endif

	oBrwFor:UpdateBrowse()
return nil

/*/{Protheus.doc} chgFilter
Função para filtrar produtos a serem exibidos em tela
@type function
@version 12.1.2510
@author Jean Carlos Pandolfo Saggin
@since 18/05/2026
@param nLocal, numeric, indica o local de onde a função está sendo chamada dentro do fonte
@return array, aColPro
/*/
static function chgFilter( nLocal )

	local aGiros   := {} as array
	local nX       := 0  as numeric
	local aTemp    := {} as array
	local cProduto := "" as character
	local nQtdNec  := 0 as numeric

	default nLocal := 0 

	if nLocal == 1	.or. nLocal == 0		// RadioBox de necessidade de compra
		aColPro := {}
		if nRadMenu == 1			// Mostra tudo
			aColPro := aClone( aFullPro )
		elseif nRadMenu == 2		// Apenas necessidade de compra
			aEval( aFullPro, {|x| iif( x[nPosNec] > 0, aAdd( aColPro, aClone(x) ), Nil ) } )
		elseif nRadMenu == 3		// Apenas produtos com risco de ruptura
			aEval( aFullPro, {|x| iif( x[nPosDur] < ( aConfig[01] + x[nPosLdT] ), aAdd( aColPro, aClone(x) ), Nil ) } )
		elseif nRadMenu == 4		// Apenas produtos no carrinho de compras
			aEval( aFullPro, {|x| iif( x[nPosChk], aAdd( aColPro, aClone(x) ), Nil ) } )
		endif
	
	endif

	if nLocal == 2 .or. nLocal == 0		// Classificações de Giro

		if lGir001		// Considera itens críticos?
			aAdd( aGiros, { aConfig[10], 100, LG_CRITICO } ) 
		EndIf
		If lGir002		// Considera itens alto giro?
			aAdd( aGiros, { aConfig[11], aConfig[10]-0.000001, LG_ALTO } ) 
		EndIf
		if lGir003		// Considera itens de medio giro?
			aAdd( aGiros, { aConfig[12], aConfig[11]-0.000001, LG_MEDIO } ) 
		EndIf
		if lGir004		// Considera itens de baixo giro?
			aAdd( aGiros, { aConfig[13], aConfig[12]-0.000001, LG_BAIXO } ) 
		EndIf
		if lGir005		// Considera itens sem giro?
			aAdd( aGiros, { 0, aConfig[13]-0.000001, LG_SEMGIRO } ) 
		EndIf
		
		// Quando o vetor de giros estiver preenchido, verifica se o produto se enquadra dentro de uma das classificações de giro
		if len( aGiros ) > 0 .and. !len( aGiros )==5
			aTemp := aClone( aColPro )
			aColPro := {}
			for nX := 1 to len( aTemp )
				if aScan( aGiros, {|x| aTemp[nX][nPosInc] >= x[1] .and. aTemp[nX][nPosInc] <= x[2] } ) > 0
					aAdd( aColPro, aClone( aTemp[nX] ) )
				endif
			next nX
		elseif len( aGiros ) == 0		// Se não estiver marcado nenhuma classificação de giro, devolve vetor de produtos vazio
			aColPro := {}
		endif

	endif

	if nLocal == 3 .or. nLocal == 0		// Perfil de cálculo (e recálculos em memória)
		// Troca do perfil de cálculo ou fórmula alterada: recalcula a sugestão bruta de cada filial com o perfil em uso
		// (no modo individual por filial, fGrpCalNec soma a sugestão já calculada de cada filial, sem usar o perfil)
		if nLocal == 3
			for nX := 1 to len( _aProdFil )
				recFilNec( nX )
			next nX
		endif
		
		for nX := 1 to len( aFullPro )
			// Componentes com sugestão materializada pela análise reversa não são recalculados pelo spinbox de dias
			if nPosOri > 2 .and. aFullPro[nX][nPosOri] == 'E'
				loop
			endif
			// Necessidade consolidada entre as filiais selecionadas (Individual ou Pool, conforme
			// aConfig[33]/MODNEC), ja distribuida de volta em _aProdFil - garante que a grid principal,
			// a tela "Qtde x Filial" (PCOMPRE) e o carrinho fiquem sempre consistentes entre si
			nQtdNec  := fGrpCalNec( aFullPro[nX][nPosPrd] )
			aFullPro[nX][nPosNec] := nQtdNec
			cProduto := aFullPro[nX][nPosPrd]
			if aScan( aColPro, {|y| y[nPosPrd] == cProduto } ) > 0
				aColPro[aScan( aColPro, {|y| y[nPosPrd] == cProduto } )][nPosNec] := nQtdNec
			endif
		next nX
	endif

	// Mantém a ordenação escolhida pelo usuário no cabeçalho da grid após filtros e recargas
	aplSort( aColPro )

return aColPro

/*/{Protheus.doc} fMarkAll
Função para marcação de todos os registros com sugestão de demanda do grid de produtos 
@type function
@version 12.1.2510
@author Jean Carlos Pandolfo Saggin
@since 19/05/2026
/*/
static function fMarkAll()
	
	local lMark := .F. as logical
	local nX    := 0 as numeric

	if len( aColPro )
		ProcRegua( len( aColPro ) )
		lMark := !aColPro[1][nPosChk]
		// Pergunta ao usuário se realmente gostaria de marcar/desmarcar tudo
		if MsgYesNo( 'Está certo(a) de que deseja '+ iif( lMark, 'adicionar', 'remover' ) +' os produtos com sugestão de compra/produção?', 'A T E N Ç Ã O !' )
			for nX := 1 to len( aColPro )
				IncProc('Avaliando produto '+ AllTrim( aColPro[nX][nPosDes] ) +'...' )
				oBrwPro:GoTo( nX )
				if ( !aColPro[nX][nPosChk] .and. lMark .and. aColPro[nX][nPosNec] > 0 ) .or. (aColPro[nX][nPosChk] .and. !lMark)
					fMarkPro()
				endif
			next nX
			oBrwPro:GoTo(1)
		endif
	endif

return Nil

/*/{Protheus.doc} btnOpRefr
Função para chamada do processo de refresh do botão de visualização das PAs
@type function
@version 12.1.2510
@author Jean Carlos Pandolfo Saggin
@since 22/05/2026
/*/
static function btnOpRefr()

	local nPAs := 0 as numeric

	DBSelectArea( 'TMPSC2' )
	TMPSC2->( DBGoTop() )
	DBEval( {|| iif( !TMPSC2->( Deleted() ), nPAs++, Nil ) } )
	if ValType( oBtnOPs ) == 'O'
		oBtnOPs:CCAPTION := cValToChar( nPAs ) + " PA(s)"
		oBtnOPs:NWIDTH   := Len( AllTrim( oBtnOPs:CCAPTION ))*10
		oBtnOPs:Refresh()
	endif
	TMPSC2->( DBGoTop() )
return Nil


/*/{Protheus.doc} ssWebOn
Indica se a rotina está em execução pela nova interface (parâmetro MV_X_PNC24 = 2). Usada pelas regras comuns às
duas interfaces para trocar uma mensagem da tela pela resposta já dada na página
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@return logical, lWeb
/*/
static function ssWebOn()
return Type( 'lSSWeb' ) == 'L' .and. lSSWeb

/*/{Protheus.doc} ssColId
Campo da grade de produtos em edição: na interface clássica, a coluna posicionada na grade; na nova interface, o
campo informado pela página (a grade clássica fica oculta)
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@return character, cId
/*/
static function ssColId()

	local cId := "" as character

	if ssWebOn() .and. Type( '_cWebFld' ) == 'C' .and. ! Empty( _cWebFld )
		cId := _cWebFld
	else
		cId := AllTrim( oBrwPro:GetColumn( oBrwPro:ColPos() ):GetID() )
	endif

return cId


// =====================================================================================================================
// NOVA INTERFACE (Opção A - Cockpit): HTML/CSS/JavaScript numa janela sem moldura com navegador embutido (TWebEngine) e
// ponte JavaScript x AdvPL (TWebChannel), no mesmo padrão do TES2CT. Escolhida pelo parâmetro MV_X_PNC24
// (1 = interface clássica, padrão; 2 = nova interface). O motor de cálculo e as regras continuam nas funções deste
// fonte: a grade de produtos, a de fornecedores e o carrinho clássicos existem num painel oculto e são posicionados
// pelas ações da página, para que a mesma regra valha nas duas interfaces.
// Protocolo: a página envia jsToAdvpl('ss', {action, requestId, payload}) e recebe advplToJs('ss', {requestId, ok,
// data, error}), sempre só com caracteres ASCII (acentos como \uXXXX).
// =====================================================================================================================
#define SS_DIRWEB   '/gmpaicom/web'
#define SS_CANAL    'ss'

/*/{Protheus.doc} ssWebMain
Abre a nova interface do SmartSupply (Opção A - Cockpit) em tela cheia, sem barra de título nem rodapé (toda a área
fica para a página): publica a página e os scripts (resources do RPO), conecta o canal com a página, cria no painel
oculto a grade de produtos e a de fornecedores no padrão clássico (reaproveitadas pelas regras deste fonte) e aguarda o
fechamento da janela, feito pelo botão Sair da página
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param aCabFor, array, colunas da grade de fornecedores (carrinhos) montadas pela rotina principal
/*/
static function ssWebMain( aCabFor )

	local aSize    := MsAdvSize() as array
	local cUrl     := "" as character
	local lMenu    := Type( 'oMainWnd' ) == 'O' as logical	// Executada a partir do menu do Protheus
	local nX       := 0 as numeric

	Private oSSCanal as object				// Canal JavaScript x AdvPL
	Private oSSJan   as object				// Janela da nova interface (diálogo sem moldura ou TWindow)
	Private oSSTim   as object				// Vigia da conexão com a página (TTimer)
	Private lSSFech  := .F. as logical		// Fechamento já confirmado (pela página ou pela pergunta de fechamento)
	Private lSSPing  := .F. as logical		// A página já se comunicou com o servidor
	Private oSSWeb   as object				// Navegador embutido (TWebEngine)
	Private oSSPanO  as object				// Painel oculto com os objetos clássicos reaproveitados
	Private aSSArq   := {} as array			// Arquivos gravados no servidor para a publicação da página
	Private lSSAbert := .F. as logical		// Janela aberta
	Private lSSCarg  := .F. as logical		// Página carregada no navegador
	Private aSSDocs  := {} as array			// Documentos gerados no último fechamento de carrinho: { tipo, filial, número }
	Private _cWebFld := "" as character		// Campo editado pela página (U_PCOMVLD não depende da coluna da grade)
	Private _nMMOpc  := 0 as numeric		// Resposta da página para "Filial Atual" (1) ou "Filiais Selecionadas" (2)
	Private _lMMCont := .F. as logical		// Resposta da página ao aviso de alteração em outras filiais
	Private _lWebOk  := .F. as logical		// Confirmação da página ao aviso de entrega centralizada
	Private _lWebWf  := .F. as logical		// Resposta da página ao envio do workflow da solicitação ao comprador
	Private oSSRot   as object				// Rótulos (IDs) por produto das filiais analisadas (U_JSROTIDS)
	Private oSSIA    as object				// Último filtro por IA interpretado (U_JSAIFLT), aplicado somente pelo servidor
	Private cSSCarK  := "" as character		// Fornecedor + loja do carrinho preparado para a página
	Private cSSAvEC  := "" as character		// Aviso de entrega centralizada com cálculo individual, exibido pela página
	// Carrinho aberto na página (mesmas variáveis do carrinho clássico - fCarCom)
	Private oBrwCar  as object
	Private oSSCbo   as object
	Private aSSCbo   := {} as array
	Private cCbo     := "" as character
	Private cGetFor  := "" as character
	Private cGetLoj  := "" as character
	Private cGetCon  := "" as character
	Private cGetDes  := "" as character
	Private cGetMai  := "" as character
	Private cContat  := "" as character
	Private cGetCom  := "" as character
	Private dGetEmi  := Date()
	Private cCboFrt  := 'C'
	Private nGetFre  := 0 as numeric
	Private nPerFre  := 0 as numeric
	Private nDescont := 0 as numeric
	Private lPrice   := .T. as logical
	Private cTransp  := "" as character
	Private cTransLj := "" as character
	Private nTotPed  := 0 as numeric
	Private nTot1UN  := 0 as numeric
	Private nTot2UN  := 0 as numeric
	Private oTotal   as object
	Private oTot1UN  as object
	Private oTot2UN  as object

	// Na nova interface os filtros de giro e o filtro rápido são aplicados na página: o servidor mantém todas as
	// linhas da análise em aColPro (mesmo conteúdo de aFullPro)
	lGir001  := .T.
	lGir002  := .T.
	lGir003  := .T.
	lGir004  := .T.
	lGir005  := .T.
	nRadMenu := 1
	// Gráfico e rótulo do painel de sazonalidade: objetos substitutos (o gráfico é desenhado pela página)
	oDash    := SSMock():New()
	oLblAna  := SSMock():New()

	cUrl := ssPublic()
	if Empty( cUrl )
		Hlp( 'NOVA INTERFACE',;
			 'Não foi possível publicar a nova interface do SmartSupply na pasta web do usuário.',;
			 'Confira se os arquivos sspnl_* da pasta src/html foram compilados no RPO como resources. Para voltar à interface clássica, '+;
			 'altere o parâmetro MV_X_PNC24 para 1.' )
	else
		oSSCanal := TWebChannel():New()
		oSSCanal:bJsToAdvpl := {|oCanal, cChave, cValor| ssRecebe( cChave, cValor ) }
		oSSCanal:connect()
		FWLogMsg( 'INFO', /*cTransactionId*/, 'SMARTSUPPLY', 'GMPAICOM', '', '01', 'Nova interface: porta do canal '+ cValToChar( oSSCanal:nPort ) +', página '+ cUrl )

		// Janela sem barra de título e sem rodapé, maximizada, com o navegador ocupando toda a área (mesmo padrão das
		// rotinas padrão do Protheus com conteúdo próprio em tela cheia): dentro do menu, diálogo sem moldura sobre a
		// janela principal; fora dele, TWindow maximizada
		if lMenu
			DEFINE MSDIALOG oSSJan TITLE "" FROM 0, 0 TO aSize[6], aSize[5] COLORS 0, 16777215 PIXEL STYLE nOr( DS_SYSMODAL, WS_MAXIMIZEBOX, WS_POPUP ) OF oMainWnd
			oSSJan:lMaximized := .T.
		else
			oSSJan := TWindow():New( 0, 0, aSize[6], aSize[5], AllTrim( SM0->M0_FILIAL ) +' | SmartSupply - Painel de Compras',,,,,,,,CLR_BLACK,CLR_WHITE,,,,,,,.F. )
		endif
		oSSJan:lEscClose := .F.
		oSSJan:bValid    := {|| ssFecVal() }

		// Painel oculto (1 x 1 pixel, coberto pelo navegador) com a grade de produtos e a de fornecedores clássicas
		oSSPanO := TPanel():New( 0, 0, , oSSJan, , .T., , , , 1, 1 )
		ssGrades( oSSPanO, aCabFor )

		oSSWeb := TWebEngine():New( oSSJan, 0, 0, Int( aSize[5] / 2 ), Int( aSize[6] / 2 ), , oSSCanal:nPort )
		oSSWeb:Align := CONTROL_ALIGN_ALLCLIENT
		oSSWeb:bLoadFinished := {|oEngine, cUrlCarg| lSSCarg := .T. }
		oSSWeb:Navigate( cUrl )

		// A janela não tem botão de fechar próprio: se a página não se comunicar (navegador sem conexão com o canal),
		// o vigia oferece o fechamento
		oSSTim := TTimer():New( 60000, {|| ssVigia() }, oSSJan )
		oSSTim:Activate()

		lSSAbert := .T.
		if lMenu
			ACTIVATE MSDIALOG oSSJan ON INIT ssCargIni( cUrl )
		else
			oSSJan:bInit := {|| ssCargIni( cUrl ) }
			oSSJan:Activate( "MAXIMIZED" )
		endif
		lSSAbert := .F.
		// Ao fechar a janela o Protheus destrói os objetos dela (o próprio diálogo, o navegador, o painel oculto e o
		// vigia) e as variáveis que apontavam para eles passam a valer Nil
		if ValType( oSSTim ) == 'O'
			oSSTim:lActive := .F.
		endif

		oSSCanal:disconnect()
		FreeObj( oSSCanal )
		oSSCanal := Nil
	endif

	for nX := 1 to len( aSSArq )
		FErase( aSSArq[nX] )
	next nX
	aSSArq := {}

return Nil

/*/{Protheus.doc} ssFecVal
Validação do fechamento da janela da nova interface: o fechamento pedido pela página (botão Sair, com as opções para
os carrinhos já respondidas) segue direto; qualquer outro passa pela mesma validação da interface clássica
(carrinhos em aberto)
@type function
@version 28.0002
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@return logical, lFecha
/*/
static function ssFecVal()

	if ! lSSFech .and. closeVld()
		lSSFech := .T.
	endif

return lSSFech

/*/{Protheus.doc} ssFecha
Fecha a janela da nova interface
@type function
@version 28.0003
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
/*/
static function ssFecha()

	if lSSAbert .and. ValType( oSSJan ) == 'O'
		lSSFech  := .T.
		lSSAbert := .F.
		if ValType( oSSTim ) == 'O'
			oSSTim:lActive := .F.
		endif
		oSSJan:End()
	endif

return Nil

/*/{Protheus.doc} ssVigia
Vigia da conexão com a página: se ela ainda não se comunicou com o servidor (navegador sem conexão com o canal),
oferece o fechamento da janela, que não tem botão de fechar próprio
@type function
@version 28.0003
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
/*/
static function ssVigia()

	if ValType( oSSTim ) == 'O'
		oSSTim:lActive := .F.
		if lSSAbert .and. ! lSSPing
			if MsgYesNo( 'A nova interface do SmartSupply não respondeu. Deseja fechar a janela?'+ CEOL +;
						 'Para usar a interface clássica, altere o parâmetro MV_X_PNC24 para 1.', 'SmartSupply' )
				ssFecha()
			elseif ValType( oSSTim ) == 'O'
				oSSTim:lActive := .T.
			endif
		endif
	endif

return Nil

/*/{Protheus.doc} ssCargIni
Na inicialização da janela, abre a página somente quando a carga feita na criação ainda não terminou
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param cUrl, character, endereço da página publicada
/*/
static function ssCargIni( cUrl )

	if ! lSSCarg .and. ValType( oSSWeb ) == 'O'
		oSSWeb:Navigate( cUrl )
	endif

return Nil

/*/{Protheus.doc} ssPublic
Grava no servidor (SS_DIRWEB) os resources da nova interface e os publica na pasta web do usuário (CpyF2Web). Cada
arquivo recebe um sufixo único por thread e instante e a página passa a referenciar os nomes publicados. O script
sspnl_init.js é gerado na hora com o contexto inicial (empresa, filial, usuário, configurações e listas) e as imagens
entram na página como data URI
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@return character, cUrl - endereço da página na pasta web do usuário (vazio quando não publicada)
/*/
static function ssPublic()

	local aRecursos := { 'sspnl_index.html', 'sspnl_theme.css', 'sspnl_app.css', 'sstwebchannel.js', 'sspnl_init.js',;
						 'sspnl_core.js', 'sspnl_ui.js', 'sspnl_dialogs.js', 'sspnl_app.js', 'sspnl_logo.png' } as array
	local oIni     as object
	local cHtml    := "" as character
	local cConteu  := "" as character
	local cId      := "" as character
	local cMime    := "" as character
	local cNome    := "" as character
	local cPubli   := "" as character
	local cUrl     := "" as character
	local lOk      := .T. as logical
	local nX       := 0 as numeric

	cId := Lower( cValToChar( ThreadId() ) +'_'+ StrTran( Time(), ':', '' ) + StrZero( Int( ( Seconds() - Int( Seconds() ) ) * 1000 ), 3 ) )

	if ! ExistDir( '/gmpaicom' )
		MakeDir( '/gmpaicom' )
	endif
	if ! ExistDir( SS_DIRWEB )
		MakeDir( SS_DIRWEB )
	endif

	cHtml := GetApoRes( aRecursos[1] )
	if ValType( cHtml ) != 'C' .or. Empty( cHtml )
		FWLogMsg( 'WARN', /*cTransactionId*/, 'SMARTSUPPLY', 'GMPAICOM', '', '01', 'Nova interface: resource '+ aRecursos[1] +' ausente no RPO' )
		lOk := .F.
	endif

	for nX := 2 to len( aRecursos )
		if lOk
			cNome  := Lower( aRecursos[nX] )
			cPubli := StrTran( cNome, '.', '_'+ cId +'.', , 1 )
			cMime  := ssMime( cNome )
			if cNome == 'sspnl_init.js'
				oIni    := ssIniCtx()
				cConteu := 'window.SS_INIT = '+ ssJAsc( oIni:toJson() ) +';'
				FreeObj( oIni )
			else
				cConteu := GetApoRes( cNome )
			endif
			if ! Empty( cMime )
				// Imagem: embutida na página (data URI). Sem o resource, a página abre sem a imagem
				if ValType( cConteu ) == 'C' .and. ! Empty( cConteu )
					cHtml := StrTran( cHtml, '"'+ cNome +'"', '"data:'+ cMime +';base64,'+ Encode64( cConteu ) +'"' )
				else
					FWLogMsg( 'WARN', /*cTransactionId*/, 'SMARTSUPPLY', 'GMPAICOM', '', '01', 'Nova interface: imagem '+ cNome +' ausente no RPO' )
				endif
			elseif ValType( cConteu ) != 'C' .or. Empty( cConteu )
				FWLogMsg( 'WARN', /*cTransactionId*/, 'SMARTSUPPLY', 'GMPAICOM', '', '01', 'Nova interface: resource '+ cNome +' ausente no RPO' )
				lOk := .F.
			elseif ! MemoWrite( SS_DIRWEB +'/'+ cPubli, cConteu )
				lOk := .F.
			else
				aAdd( aSSArq, SS_DIRWEB +'/'+ cPubli )
				if Empty( CpyF2Web( SS_DIRWEB +'/'+ cPubli, .T., .F., .F. ) )
					lOk := .F.
				else
					cHtml := StrTran( cHtml, '"'+ cNome +'"', '"'+ cPubli +'"' )
				endif
			endif
		endif
	next nX

	if lOk
		cPubli := StrTran( Lower( aRecursos[1] ), '.', '_'+ cId +'.', , 1 )
		if MemoWrite( SS_DIRWEB +'/'+ cPubli, cHtml )
			aAdd( aSSArq, SS_DIRWEB +'/'+ cPubli )
			cUrl := CpyF2Web( SS_DIRWEB +'/'+ cPubli, .T., .F., .F. )
		endif
	endif

	if Empty( cUrl )
		FWLogMsg( 'WARN', /*cTransactionId*/, 'SMARTSUPPLY', 'GMPAICOM', '', '01', 'Nova interface: não foi possível publicar a página na pasta web do usuário (CpyF2Web)' )
	endif

return cUrl

/*/{Protheus.doc} ssMime
Tipo MIME de um resource de imagem pela extensão
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param cNome, character, nome do resource
@return character, cMime - vazio quando o resource não é imagem
/*/
static function ssMime( cNome )

	local cExt  := Lower( SubStr( cNome, Rat( '.', cNome ) + 1 ) ) as character
	local cMime := "" as character

	do case
	case cExt == 'png'
		cMime := 'image/png'
	case cExt == 'jpg' .or. cExt == 'jpeg'
		cMime := 'image/jpeg'
	case cExt == 'gif'
		cMime := 'image/gif'
	endcase

return cMime

/*/{Protheus.doc} ssRecebe
Trata as mensagens enviadas pela página (TWebChannel:bJsToAdvpl): executa a ação, protege a janela de erros de
execução (registrados no log do servidor e devolvidos à página) e devolve a resposta
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param cChave, character, chave da mensagem (somente 'ss' é tratada)
@param cValor, character, JSON {action, requestId, payload}
/*/
static function ssRecebe( cChave, cValor )

	local oMsg    := JsonObject():New() as object
	local oRet    as object
	local oFalha  as object
	local bErro   as codeblock
	local cAcao   := "" as character
	local cReqId  := "" as character
	local cErro   := "" as character
	local cPilha  := "" as character
	local lOk     := .F. as logical
	local xParser

	if cChave == SS_CANAL
		lSSPing := .T.
		xParser := oMsg:FromJson( cValToChar( cValor ) )
		if ValType( xParser ) != 'C'
			cAcao  := cValToChar( oMsg['action'] )
			cReqId := cValToChar( oMsg['requestId'] )
			bErro  := ErrorBlock( {|oErr| oFalha := oErr, Break( oErr ) } )
			Begin Sequence
				oRet := ssAcao( cAcao, oMsg['payload'] )
				lOk  := .T.
			Recover
				lOk    := .F.
				cErro  := 'Falha ao processar a ação '+ cAcao +': '+ AllTrim( oFalha:Description )
				cPilha := ssPilha( oFalha:ErrorStack )
				FWLogMsg( 'ERROR', /*cTransactionId*/, 'SMARTSUPPLY', 'GMPAICOM', '', '02', cErro + CEOL + oFalha:ErrorStack )
			End Sequence
			ErrorBlock( bErro )
			// Regra de negócio não atendida: a mensagem vai em error e os demais dados da resposta seguem para a página
			// (pendências, linhas a restaurar, telas a abrir); falha de execução devolve só a mensagem
			if lOk .and. ValType( oRet ) == 'J' .and. oRet:hasProperty( '__erro' ) .and. ! Empty( oRet['__erro'] )
				cErro := oRet['__erro']
				lOk   := .F.
			elseif ! lOk .or. ValType( oRet ) != 'J'
				oRet := JsonObject():New()
				// Falha de execução: a pilha de chamadas vai para os detalhes técnicos do aviso da página (diagnóstico)
				if ! Empty( cPilha )
					oRet['pilha'] := cPilha
				endif
			endif
			ssEnviar( cReqId, lOk, oRet, cErro )
			FreeObj( oRet )
		endif
	endif
	FreeObj( oMsg )

return Nil

/*/{Protheus.doc} ssPilha
Primeiras linhas da pilha de chamadas de uma falha (descrição, fonte e linha de cada chamada), exibidas nos detalhes
técnicos do aviso de falha da página
@type function
@version 28.0006
@author Jean Carlos Pandolfo Saggin
@since 27/11/2026
@param cPilha, character, pilha completa (ErrorStack)
@return character, cRet
/*/
static function ssPilha( cPilha )

	local aLin := {} as array
	local cRet := "" as character
	local nX   := 0 as numeric

	if ValType( cPilha ) == 'C'
		aLin := StrTokArr( StrTran( cPilha, Chr(13), '' ), Chr(10) )
		for nX := 1 to Min( len( aLin ), 15 )
			cRet += AllTrim( aLin[nX] ) + Chr(10)
		next nX
	endif

return cRet

/*/{Protheus.doc} ssEnviar
Devolve à página a resposta de uma ação (advplToJs), somente com caracteres ASCII
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param cReqId, character, identificador da requisição feita pela página
@param lOk, logical, .T. quando a ação foi concluída
@param oDados, object, dados da resposta (JsonObject)
@param cErro, character, mensagem de erro (quando lOk = .F.)
/*/
static function ssEnviar( cReqId, lOk, oDados, cErro )

	local oResp := JsonObject():New() as object

	if lSSAbert .and. ValType( oSSCanal ) == 'O'
		oResp['requestId'] := cReqId
		oResp['ok']        := lOk
		oResp['error']     := cErro
		oResp['data']      := oDados
		oSSCanal:advplToJs( SS_CANAL, ssJAsc( oResp:toJson() ) )
	endif
	FreeObj( oResp )

return Nil

/*/{Protheus.doc} ssJAsc
Converte os caracteres não ASCII (CP-1252) de um texto JSON em escapes Unicode (\uXXXX). Copia os trechos ASCII de uma
vez e só concatena nos caracteres especiais, para não degradar com textos grandes (mesma conversão do TES2CT)
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param cTexto, character, texto JSON
@return character, cAscii - texto somente com caracteres ASCII
/*/
static function ssJAsc( cTexto )

	local aMapa  := { 8364, 129, 8218, 402, 8222, 8230, 8224, 8225, 710, 8240, 352, 8249, 338, 141, 381, 143,;
					  144, 8216, 8217, 8220, 8221, 8226, 8211, 8212, 732, 8482, 353, 8250, 339, 157, 382, 376 } as array
	local cAscii := "" as character
	local nAsc   := 0 as numeric
	local nCod   := 0 as numeric
	local nIni   := 1 as numeric
	local nLen   := Len( cTexto ) as numeric
	local nX     := 0 as numeric

	for nX := 1 to nLen
		nAsc := Asc( SubStr( cTexto, nX, 1 ) )
		if nAsc >= 128
			// 160 a 255 coincidem com o Unicode; 128 a 159 são os símbolos próprios do CP-1252
			nCod := nAsc
			if nAsc <= 159
				nCod := aMapa[ nAsc - 127 ]
			endif
			cAscii += SubStr( cTexto, nIni, nX - nIni ) + '\u' + ssHexJs( nCod )
			nIni := nX + 1
		endif
	next nX

	if nIni == 1
		cAscii := cTexto
	elseif nIni <= nLen
		cAscii += SubStr( cTexto, nIni )
	endif

return cAscii

/*/{Protheus.doc} ssHexJs
Número inteiro positivo em hexadecimal com 4 dígitos (minúsculos)
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param nValor, numeric, número inteiro positivo
@return character, cHex
/*/
static function ssHexJs( nValor )

	local cDig := "0123456789abcdef" as character
	local cRet := "" as character
	local nX   := 0 as numeric

	for nX := 1 to 4
		cRet   := SubStr( cDig, ( nValor % 16 ) + 1, 1 ) + cRet
		nValor := Int( nValor / 16 )
	next nX

return cRet

/*/{Protheus.doc} ssTxtIn
Converte para CP-1252 um texto recebido da página, quando ele vier em UTF-8
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param xTexto, variant, valor recebido
@return character, cRet - texto em CP-1252 (vazio quando o valor não é texto)
/*/
static function ssTxtIn( xTexto )

	local cRet := "" as character
	local xDec

	if ValType( xTexto ) == 'C'
		cRet := xTexto
		xDec := DecodeUTF8( xTexto )
		if ValType( xDec ) == 'C' .and. ! ( Empty( xDec ) .and. ! Empty( xTexto ) )
			cRet := xDec
		endif
	elseif ValType( xTexto ) == 'N'
		cRet := cValToChar( xTexto )
	endif

return cRet

/*/{Protheus.doc} ssNum
Valor numérico recebido da página (texto com vírgula ou ponto, ou número)
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param xValor, variant, valor recebido
@return numeric, nRet
/*/
static function ssNum( xValor )

	local nRet := 0 as numeric
	local cVal := "" as character

	if ValType( xValor ) == 'N'
		nRet := xValor
	elseif ValType( xValor ) == 'C'
		cVal := AllTrim( xValor )
		if At( ',', cVal ) > 0
			cVal := StrTran( StrTran( cVal, '.', '' ), ',', '.' )
		endif
		nRet := Val( cVal )
	endif

return nRet

/*/{Protheus.doc} ssDt
Data no formato aaaa-mm-dd para a página (vazio quando a data está em branco)
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param dData, date, data
@return character, cRet
/*/
static function ssDt( dData )

	local cRet := "" as character

	if ValType( dData ) == 'D' .and. ! Empty( dData )
		cRet := Transform( DtoS( dData ), '@R 9999-99-99' )
	endif

return cRet

/*/{Protheus.doc} ssGrades
Cria no painel oculto da nova interface a grade de fornecedores (carrinhos) e a grade de produtos com a mesma
estrutura da interface clássica. As regras deste fonte posicionam e atualizam essas grades (oBrwPro:nAt, SetArray,
UpdateBrowse) e continuam valendo sem alteração; a página recebe os dados delas
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPan, object, painel oculto
@param aCabFor, array, colunas da grade de fornecedores
/*/
static function ssGrades( oPan, aCabFor )

	local nRot    := 0 as numeric
	local nRotCol := rotQtdCol() as numeric

	oBrwFor := FWBrowse():New( oPan )
	oBrwFor:SetDataTable()
	oBrwFor:SetAlias( 'FORTMP' )
	aEval( aCabFor, {|x| oBrwFor:AddColumn( aClone( x ) ) } )
	oBrwFor:DisableReport()
	oBrwFor:DisableConfig()
	oBrwFor:Activate()

	oBrwPro := FWBrowse():New( oPan )
	oBrwPro:SetDataArray()
	oBrwPro:SetArray( aColPro )
	oBrwPro:DisableReport()
	oBrwPro:AddMarkColumn( {|| 'LBNO' }, {|| Nil }, {|| Nil } )
	for nRot := 1 to nRotCol
		oBrwPro:AddStatusColumn( &("{|| rotCor( "+ cValToChar( nRot ) +" ) }"), {|| Nil } )
	next nRot
	oBrwPro:SetColumns( aHeaPro )
	oBrwPro:Activate()

return Nil


/*/{Protheus.doc} ssIniCtx
Contexto inicial da nova interface, gravado no script sspnl_init.js publicado com a página: empresa, filial, usuário,
versão, configurações internas, filiais, perfis, rótulos, colunas da grade, filtros em uso e processo salvo
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@return object, oCtx (JsonObject)
/*/
static function ssIniCtx()

	local oCtx    := JsonObject():New() as object
	local oCfg    := JsonObject():New() as object
	local oUsr    := JsonObject():New() as object
	local oFil    as object
	local oCol    as object
	local oPfl    as object
	local oRot    as object
	local aFilEmp := getFilData( _aFil ) as array
	local aPerfis := U_JSPFLCBO( cPerfil ) as array
	local aRotLis := U_JSROTLIS() as array
	local aLista  := {} as array
	local cFilBkp := cFilAnt as character
	local nX      := 0 as numeric

	oCtx['empresa']      := AllTrim( cEmpAnt )
	oCtx['empresaNome']  := AllTrim( SM0->M0_NOMECOM )
	oCtx['filialAcesso'] := cFilAnt
	oCtx['filialNome']   := AllTrim( SM0->M0_FILIAL )
	oCtx['versao']       := U_JSGETVER()
	oCtx['ucm']          := cLastRun
	oCtx['ucr']          := cLastRev
	oCtx['hoje']         := ssDt( Date() )
	oCtx['dias']         := nSpinBx
	oCtx['perfil']       := cPerfil
	oCtx['tpDoc']        := _cPedSol

	oUsr['cod']       := RetCodUsr()
	oUsr['nome']      := AllTrim( UsrFullName( RetCodUsr() ) )
	oUsr['admin']     := FWIsAdmin()
	oUsr['podePreco'] := RetCodUsr() $ AllTrim( SuperGetMv( 'MV_X_PNC15',, '000000' ) ) .or. FWIsAdmin()
	oCtx['usuario']   := oUsr

	oCfg['PRJEST'] := aConfig[01]
	oCfg['ITECRI'] := aConfig[02]
	oCfg['ITEALT'] := aConfig[03]
	oCfg['ITEMED'] := aConfig[04]
	oCfg['ITEBAI'] := aConfig[05]
	oCfg['ITESEM'] := aConfig[06]
	oCfg['TIPANA'] := cCboAna
	oCfg['QTDANA'] := nGetQtd
	oCfg['INDCRI'] := aConfig[10]
	oCfg['INDALT'] := aConfig[11]
	oCfg['INDMED'] := aConfig[12]
	oCfg['INDBAI'] := aConfig[13]
	oCfg['TPDIAS'] := aConfig[15]
	oCfg['TIPOS']  := AllTrim( aConfig[21] )
	oCfg['EMSATU'] := aConfig[24] == 'S'
	oCfg['CMT']    := aConfig[29] == 'S'
	oCfg['MODNEC'] := aConfig[33]
	oCfg['ENTCEN'] := AllTrim( SuperGetMv( 'MV_X_PNC23',, '1' ) )
	oCfg['ROTCOL'] := rotQtdCol()
	oCfg['IAFILTRO'] := iaAtiva()
	oCfg['GPTP']   := SB1->( FieldPos( 'B1_XGPTP' ) ) > 0
	oCfg['F3GRUPO'] := cFdGroup == 'B1_GRUPO'		// Pesquisa padrão do grupo de produtos no filtro
	oCtx['cfg']    := oCfg

	// Filiais da empresa, com o uso do indicador de produto (MV_ARQPROD) de cada uma
	for nX := 1 to len( aFilEmp )
		oFil := JsonObject():New()
		oFil['cod']  := aFilEmp[nX][2]
		oFil['nome'] := aFilEmp[nX][3]
		cFilAnt := PadR( aFilEmp[nX][2], len( cFilBkp ) )
		oFil['usaSBZ'] := U_JSUSASBZ()
		aAdd( aLista, oFil )
	next nX
	cFilAnt := cFilBkp
	oCtx['filiais'] := aLista
	oCtx['filSel']  := ssTrimArr( _aFil )

	aLista := {}
	for nX := 1 to len( aPerfis )
		oPfl := JsonObject():New()
		oPfl['id']   := SubStr( aPerfis[nX], 1, At( '=', aPerfis[nX] ) - 1 )
		oPfl['desc'] := SubStr( aPerfis[nX], At( '=', aPerfis[nX] ) + 1 )
		aAdd( aLista, oPfl )
	next nX
	oCtx['perfis'] := aLista

	aLista := {}
	for nX := 1 to len( aRotLis )
		oRot := JsonObject():New()
		oRot['id']   := aRotLis[nX][1]
		oRot['nome'] := aRotLis[nX][2]
		oRot['cor']  := aRotLis[nX][3]
		aAdd( aLista, oRot )
	next nX
	oCtx['rotulos'] := aLista

	// Colunas da grade (mesma definição da interface clássica, inclusive campos de pontos de entrada)
	aLista := {}
	for nX := 1 to len( aHeaPro )
		oCol := JsonObject():New()
		oCol['id']  := AllTrim( aHeaPro[nX][17] )
		oCol['t']   := AllTrim( aHeaPro[nX][1] )
		oCol['tp']  := aHeaPro[nX][3]
		oCol['dec'] := aHeaPro[nX][7]
		oCol['ed']  := aHeaPro[nX][8]
		aAdd( aLista, oCol )
	next nX
	oCtx['colunas'] := aLista

	oCtx['filtros']   := ssFiltJs()
	oCtx['restaurar'] := File( U_JSPATHSV() ) .and. aConfig[29] == 'S'

return oCtx

/*/{Protheus.doc} ssTrimArr
Copia um vetor de textos sem espaços à direita (códigos de filial para a página)
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param aOrig, array, vetor de textos
@return array, aRet
/*/
static function ssTrimArr( aOrig )

	local aRet := {} as array

	aEval( aOrig, {|x| aAdd( aRet, AllTrim( x ) ) } )

return aRet

/*/{Protheus.doc} ssFiltJs
Filtros da análise em uso (tela de filtro), para a página preencher a tela de filtro da nova interface
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@return object, oFil (JsonObject)
/*/
static function ssFiltJs()

	local oFil := JsonObject():New() as object
	local oRot := JsonObject():New() as object

	oFil['nome']   := AllTrim( _aFilters[1] )
	oFil['tipos']  := AllTrim( _aFilters[2] )
	oFil['forn']   := AllTrim( _aFilters[3] )
	oFil['grupo']  := AllTrim( _aFilters[4] )
	oFil['prod']   := AllTrim( _aFilters[5] )
	oFil['loja']   := AllTrim( _aFilters[6] )
	oFil['gptp']   := ""
	if ValType( _aFilters[7] ) == 'C'
		oFil['gptp'] := AllTrim( _aFilters[7] )
	endif
	oRot['todos'] := aFilRot[1]
	oRot['ids']   := aFilRot[2]
	oRot['sem']   := aFilRot[3]
	oFil['rot']    := oRot
	oFil['iaTexto'] := AllTrim( cAITexto )
	oFil['iaWhere'] := AllTrim( cAIWhere )

return oFil

/*/{Protheus.doc} ssLinhas
Linhas da grade de produtos para a página: identificadores das colunas (aHeaPro) e, por produto, os valores na mesma
ordem, seguidos da marcação (carrinho), do índice de giro e dos IDs dos rótulos; mais o nome fantasia de cada
fornecedor presente na análise
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param aCods, array, (opcional) somente estes produtos; vazio = todos
@return object, oRet (JsonObject)
/*/
static function ssLinhas( aCods )

	local oRet   := JsonObject():New() as object
	local oFor   := JsonObject():New() as object
	local aCpo   := {} as array
	local aLin   := {} as array
	local aRows  := {} as array
	local cChave := "" as character
	local nX     := 0 as numeric

	default aCods := {}

	aEval( aHeaPro, {|x| aAdd( aCpo, AllTrim( x[17] ) ) } )
	aAdd( aCpo, 'CHK' )
	aAdd( aCpo, 'INC' )
	aAdd( aCpo, 'ROT' )
	oRet['f'] := aCpo

	for nX := 1 to len( aColPro )
		if len( aCods ) == 0 .or. aScan( aCods, {|x| AllTrim( x ) == AllTrim( aColPro[nX][nPosPrd] ) } ) > 0
			aLin := ssLinha( nX )
			aAdd( aRows, aLin )
			cChave := aColPro[nX][nPosFor] + aColPro[nX][nPosLoj]
			if ! Empty( cChave ) .and. ! oFor:hasProperty( AllTrim( cChave ) )
				oFor[ AllTrim( cChave ) ] := AllTrim( RetField( 'SA2', 1, FWxFilial( 'SA2' ) + cChave, 'A2_NREDUZ' ) )
			endif
		endif
	next nX
	oRet['r']  := aRows
	oRet['fn'] := oFor

return oRet

/*/{Protheus.doc} ssLinha
Valores de uma linha da grade de produtos para a página (datas como aaaa-mm-dd, textos sem espaços à direita),
seguidos da marcação, do índice de giro e dos IDs dos rótulos do produto
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param nLin, numeric, linha de aColPro
@return array, aLin
/*/
static function ssLinha( nLin )

	local aLin  := {} as array
	local xVal
	local nX    := 0 as numeric
	local cProd := AllTrim( aColPro[nLin][nPosPrd] ) as character

	for nX := 1 to len( aHeaPro )
		xVal := aColPro[nLin][nX + 2]
		if ValType( xVal ) == 'D'
			xVal := ssDt( xVal )
		elseif ValType( xVal ) == 'C'
			xVal := AllTrim( xVal )
		elseif ValType( xVal ) == 'U'
			xVal := ""
		endif
		aAdd( aLin, xVal )
	next nX
	aAdd( aLin, aColPro[nLin][nPosChk] )
	aAdd( aLin, aColPro[nLin][nPosInc] )
	if ValType( oSSRot ) == 'J' .and. oSSRot:hasProperty( cProd )
		aAdd( aLin, oSSRot[cProd] )
	else
		aAdd( aLin, {} )
	endif

return aLin

/*/{Protheus.doc} ssCarts
Resumo dos carrinhos por fornecedor (itens, total, lead time calculado e informado, filiais), produtos marcados e
quantidade de produtos acabados aguardando produção
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@return object, oRet (JsonObject)
/*/
static function ssCarts()

	local oRet   := JsonObject():New() as object
	local oCar   as object
	local aLista := {} as array
	local aChave := {} as array
	local aPrd   := {} as array
	local aFils  := {} as array
	local cChave := "" as character
	local cFil   := "" as character
	local nPos   := 0 as numeric
	local nX     := 0 as numeric
	local nPAs   := 0 as numeric

	for nX := 1 to len( aCarFil )
		cChave := aCarFil[nX][carPos('C7_FORNECE')] + aCarFil[nX][carPos('C7_LOJA')]
		cFil   := AllTrim( aCarFil[nX][len(aCarFil[nX])] )
		nPos   := aScan( aChave, {|x| x == cChave } )
		if nPos == 0
			aAdd( aChave, cChave )
			aAdd( aPrd, {} )
			aAdd( aFils, {} )
			oCar := JsonObject():New()
			oCar['key']      := AllTrim( cChave )
			oCar['forn']     := aCarFil[nX][carPos('C7_FORNECE')]
			oCar['loja']     := aCarFil[nX][carPos('C7_LOJA')]
			oCar['nome']     := AllTrim( RetField( 'SA2', 1, FWxFilial( 'SA2' ) + cChave, 'A2_NOME' ) )
			oCar['fantasia'] := AllTrim( RetField( 'SA2', 1, FWxFilial( 'SA2' ) + cChave, 'A2_NREDUZ' ) )
			oCar['total']    := 0
			oCar['ltCalc']   := 0
			oCar['ltInf']    := 0
			FORTMP->( DBSetOrder( 2 ) )
			if FORTMP->( DBSeek( cChave ) )
				oCar['ltCalc'] := FORTMP->LEADTIME
			endif
			if SA2->( FieldPos( 'A2_X_LTIME' ) ) > 0
				oCar['ltInf'] := RetField( 'SA2', 1, FWxFilial( 'SA2' ) + cChave, 'A2_X_LTIME' )
			endif
			aAdd( aLista, oCar )
			nPos := len( aChave )
		endif
		aLista[nPos]['total'] := aLista[nPos]['total'] + aCarFil[nX][carPos('TOTAL')]
		if aScan( aPrd[nPos], {|x| x == aCarFil[nX][carPos('C7_PRODUTO')] } ) == 0
			aAdd( aPrd[nPos], aCarFil[nX][carPos('C7_PRODUTO')] )
		endif
		if aScan( aFils[nPos], {|x| x == cFil } ) == 0
			aAdd( aFils[nPos], cFil )
		endif
	next nX

	for nX := 1 to len( aLista )
		aLista[nX]['itens'] := len( aPrd[nX] )
		aLista[nX]['fils']  := aFils[nX]
	next nX

	if Select( 'TMPSC2' ) > 0
		TMPSC2->( DBGoTop() )
		while ! TMPSC2->( EOF() )
			nPAs++
			TMPSC2->( DBSkip() )
		end
	endif

	oRet['lista'] := aLista
	oRet['pas']   := nPAs

return oRet

/*/{Protheus.doc} ssPosic
Posiciona a grade de produtos (oculta) no produto informado, para as regras que trabalham com a linha posicionada
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param cProd, character, código do produto
@return numeric, nLin - linha em aColPro (zero quando o produto não está na análise)
/*/
static function ssPosic( cProd )

	local nLin := aScan( aColPro, {|x| AllTrim( x[nPosPrd] ) == AllTrim( cProd ) } ) as numeric

	if nLin > 0
		oBrwPro:GoTo( nLin )
	endif

return nLin

/*/{Protheus.doc} ssDetal
Detalhe do produto para a página: valores por filial analisada (sugestão, consumo, médias, mês atual, estoque mínimo e
máximo com a origem SBZ/SB1, saldo, empenho, pedidos, duração e lead time) e fornecedores vinculados com preço e lead
time
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param cProd, character, código do produto
@return object, oRet (JsonObject)
/*/
static function ssDetal( cProd )

	local oRet    := JsonObject():New() as object
	local oFil    as object
	local oFor    as object
	local aIdx    := {} as array
	local aLista  := {} as array
	local aSnp    := {} as array
	local aMM     := {} as array
	local cFil    := "" as character
	local cAlias  := "" as character
	local cProdP  := "" as character
	local lUsaInd := mmUsaInd() as logical
	local nLin    := ssPosic( cProd ) as numeric
	local nX      := 0 as numeric

	if nLin == 0
		oRet['__erro'] := 'O produto '+ AllTrim( cProd ) +' não está na análise.'
		return oRet
	endif
	cProdP := aColPro[nLin][nPosPrd]

	aIdx := idxProd( cProdP )
	for nX := 1 to len( aIdx )
		cFil := _aProdFil[aIdx[nX]][len(_aProdFil[aIdx[nX]])]
		aSnp := getSnpMed( cFil, cProdP )
		aMM  := getMinMax( cFil, cProdP )
		oFil := JsonObject():New()
		oFil['fil']    := AllTrim( cFil )
		oFil['nome']   := fName( cFil )
		oFil['nec']    := _aProdFil[aIdx[nX]][nPosNec]
		oFil['cons']   := _aProdFil[aIdx[nX]][nPosCon]
		oFil['m12']    := aSnp[1]
		oFil['m6']     := aSnp[2]
		oFil['m3']     := aSnp[3]
		oFil['ant']    := aSnp[4]
		oFil['atual']  := getMedia( cFil, cProdP, 1 )
		oFil['emin']   := aMM[1]
		oFil['emax']   := aMM[2]
		oFil['orig']   := Left( mmChave( cFil, cProdP, lUsaInd ), 3 )
		oFil['saldo']  := _aProdFil[aIdx[nX]][nPosEmE]
		oFil['emp']    := _aProdFil[aIdx[nX]][nPosVen]
		oFil['comp']   := _aProdFil[aIdx[nX]][nPosQtd]
		oFil['sol']    := _aProdFil[aIdx[nX]][nPosSol]
		oFil['dur']    := _aProdFil[aIdx[nX]][nPosDur]
		oFil['durPrv'] := _aProdFil[aIdx[nX]][nPosDuP]
		oFil['lt']     := _aProdFil[aIdx[nX]][nPosLdT]
		aAdd( aLista, oFil )
	next nX
	oRet['fil'] := aLista

	aLista := {}
	cAlias := MPSysOpenQuery( querySupplyers( aColPro, oBrwPro ) )
	while ! ( cAlias )->( EOF() )
		oFor := JsonObject():New()
		oFor['forn']   := ( cAlias )->A5_FORNECE
		oFor['loja']   := ( cAlias )->A5_LOJA
		oFor['nome']   := AllTrim( ( cAlias )->A2_NOME )
		oFor['codPrf'] := AllTrim( ( cAlias )->A5_CODPRF )
		oFor['preco']  := priceSupplier( cProdP, ( cAlias )->A5_FORNECE, ( cAlias )->A5_LOJA )
		oFor['ltCalc'] := calcLt( cProdP, ( cAlias )->A5_FORNECE, ( cAlias )->A5_LOJA )
		oFor['ltInf']  := ( cAlias )->LDTIMEI
		oFor['atual']  := ( cAlias )->A5_FORNECE + ( cAlias )->A5_LOJA == aColPro[nLin][nPosFor] + aColPro[nLin][nPosLoj]
		aAdd( aLista, oFor )
		( cAlias )->( DBSkip() )
	end
	( cAlias )->( DBCloseArea() )
	oRet['forn'] := aLista
	oRet['linha'] := ssLinha( nLin )

return oRet

/*/{Protheus.doc} ssSaz
Histórico de consumo do produto para o gráfico da página: executa a mesma rotina do gráfico da interface clássica
(fLoadAna) com o tipo, a quantidade de períodos e a filial pedidos, recolhendo as séries no objeto substituto do
gráfico (SSMock, criado na abertura da nova interface) em vez de desenhá-las
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param cProd, character, código do produto
@param cTipo, character, tipo do período (1=Diário 2=Semanal 3=Mensal 4=Misto)
@param nQtd, numeric, quantidade de períodos
@param cFilG, character, filial do gráfico (YY = filiais da análise, XX = todas, ou o código da filial)
@return object, oRet (JsonObject) - labels, values e unidade
/*/
static function ssSaz( cProd, cTipo, nQtd, cFilG )

	local oRet    := JsonObject():New() as object
	local aLbl    := {} as array
	local aVal    := {} as array
	local cAnaBkp := cCboAna as character
	local nQtdBkp := nGetQtd as numeric
	local cFilBkp := cCboFil as character
	local nX      := 0 as numeric

	if ssPosic( cProd ) == 0
		oRet['__erro'] := 'O produto '+ AllTrim( cProd ) +' não está na análise.'
		return oRet
	endif

	cCboAna := cTipo
	nGetQtd := nQtd
	cCboFil := cFilG
	fLoadAna()
	for nX := 1 to len( oDash:aSeries )
		aAdd( aLbl, oDash:aSeries[nX][1] )
		aAdd( aVal, oDash:aSeries[nX][2] )
	next nX
	oRet['labels'] := aLbl
	oRet['values'] := aVal
	oRet['unid']   := oLblAna:cCaption
	cCboAna := cAnaBkp
	nGetQtd := nQtdBkp
	cCboFil := cFilBkp

return oRet

/*/{Protheus.doc} SSMock
Objeto substituto dos controles visuais da interface clássica que não existem na nova interface (gráfico e rótulo do
painel de sazonalidade): aceita as mesmas chamadas, sem desenhar nada, e guarda as séries para a página
@type class
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
/*/
Class SSMock

	Data aSeries
	Data cCaption
	Data cPicture

	Method New() Constructor
	Method Activate()
	Method DeActivate()
	Method SetPicture( cPict )
	Method AddSerie( cTitulo, nValor )
	Method Refresh()

EndClass

/*/{Protheus.doc} New
Construtor do objeto substituto
@type method
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@return object, self
/*/
Method New() Class SSMock

	::aSeries  := {}
	::cCaption := ""
	::cPicture := ""

Return Self

/*/{Protheus.doc} Activate
Sem efeito (o gráfico é desenhado pela página)
@type method
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
/*/
Method Activate() Class SSMock
Return Nil

/*/{Protheus.doc} DeActivate
Limpa as séries recolhidas
@type method
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
/*/
Method DeActivate() Class SSMock

	::aSeries := {}

Return Nil

/*/{Protheus.doc} SetPicture
Guarda a máscara dos valores
@type method
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param cPict, character, máscara
/*/
Method SetPicture( cPict ) Class SSMock

	::cPicture := cPict

Return Nil

/*/{Protheus.doc} AddSerie
Recolhe uma série (rótulo e valor) do gráfico
@type method
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param cTitulo, character, rótulo da barra
@param nValor, numeric, valor
/*/
Method AddSerie( cTitulo, nValor ) Class SSMock

	aAdd( ::aSeries, { cTitulo, nValor } )

Return Nil

/*/{Protheus.doc} Refresh
Sem efeito
@type method
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
/*/
Method Refresh() Class SSMock
Return Nil

/*/{Protheus.doc} ssAcao
Despacha a ação pedida pela página da nova interface para a função que a executa. Toda resposta é um JsonObject;
quando a ação não pode ser concluída por uma regra de negócio, a função devolve a mensagem na propriedade __erro
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param cAcao, character, nome da ação
@param oPay, object, parâmetros da ação (JsonObject)
@return object, oRet (JsonObject)
/*/
static function ssAcao( cAcao, oPay )

	local oRet as object

	if ValType( oPay ) != 'J'
		oPay := JsonObject():New()
	endif

	do case
	case cAcao == 'ping'
		oRet := JsonObject():New()
		oRet['ok'] := .T.
	case cAcao == 'restaurar'
		oRet := ssRestaur( oPay )
	case cAcao == 'carga'
		oRet := ssCarga( .T. )
	case cAcao == 'filtro'
		oRet := ssFiltro( oPay )
	case cAcao == 'iaInterp'
		oRet := ssIAInt( oPay )
	case cAcao == 'iaAplica'
		oRet := ssIAApl()
	case cAcao == 'dias'
		nSpinBx := Min( Max( Int( ssNum( oPay['dias'] ) ), 1 ), 360 )
		oRet := ssCarga( .T. )
	case cAcao == 'perfil'
		oRet := ssPerfil( oPay )
	case cAcao == 'filiais'
		oRet := ssFiliais( oPay )
	case cAcao == 'marcar'
		oRet := ssMarcar( oPay )
	case cAcao == 'marcarTodos'
		oRet := ssMarcaT( oPay )
	case cAcao == 'editar'
		oRet := ssEditar( oPay )
	case cAcao == 'mmInfo'
		oRet := ssMMInfo( oPay )
	case cAcao == 'qtdFil'
		oRet := ssQtdFil( oPay )
	case cAcao == 'desfazer'
		oRet := ssDesfaz( oPay )
	case cAcao == 'detalhe'
		oRet := ssDetal( ssTxtIn( oPay['cod'] ) )
	case cAcao == 'saz'
		oRet := ssSaz( ssTxtIn( oPay['cod'] ), ssTxtIn( oPay['tipo'] ), Int( ssNum( oPay['qtd'] ) ), ssTxtIn( oPay['fil'] ) )
	case cAcao == 'fornBusca'
		oRet := ssFornBus( oPay )
	case cAcao == 'trocaForn'
		oRet := ssTrocaFor( oPay )
	case cAcao == 'fornRemove'
		oRet := ssFornRem( oPay )
	case cAcao == 'f3'
		oRet := ssF3( oPay )
	case cAcao == 'f3busca'
		oRet := ssF3Bus( oPay )
	case cAcao == 'carAbrir'
		oRet := ssCarAbre( oPay )
	case cAcao == 'carItem'
		oRet := ssCarItem( oPay )
	case cAcao == 'carRep'
		oRet := ssCarRep( oPay )
	case cAcao == 'carDel'
		oRet := ssCarDel( oPay )
	case cAcao == 'carCab'
		oRet := ssCarCab( oPay )
	case cAcao == 'carGerar'
		oRet := ssCarGera( oPay )
	case cAcao == 'carEsvazia'
		oRet := ssCarVaz()
	case cAcao == 'pedImp'
		oRet := ssPedImp( oPay )
	case cAcao == 'pedMail'
		oRet := ssPedMail( oPay )
	case cAcao == 'pedidos'
		oRet := ssPedidos( oPay )
	case cAcao == 'solic'
		oRet := ssSolic( oPay )
	case cAcao == 'ops'
		oRet := ssOps( oPay )
	case cAcao == 'empenhos'
		oRet := ssEmpen( oPay )
	case cAcao == 'entradas'
		oRet := ssEntrad( oPay )
	case cAcao == 'saidas'
		oRet := ssSaidas( oPay )
	case cAcao == 'nativo'
		oRet := ssNativo( oPay )
	case cAcao == 'salvar'
		oRet := ssSalvar()
	case cAcao == 'sair'
		oRet := ssSair( oPay )
	otherwise
		oRet := JsonObject():New()
		oRet['__erro'] := 'Ação desconhecida: '+ cAcao
	endcase

return oRet

/*/{Protheus.doc} ssInfo
Situação geral da análise para a página: dias de projeção, perfil, filiais, filtros, últimos cálculos, entrega
centralizada, tipo de documento, produtos acabados aguardando produção e aviso pendente de entrega centralizada
@type function
@version 28.0004
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@return object, oInf (JsonObject)
/*/
static function ssInfo()

	local oInf := JsonObject():New() as object

	oInf['dias']    := nSpinBx
	oInf['perfil']  := AllTrim( cPerfil )
	oInf['filSel']  := ssTrimArr( _aFil )
	oInf['filtros'] := ssFiltJs()
	// Grade limpa sem pesquisa (filtro cancelado): a página orienta o usuário a escolher os produtos no filtro
	oInf['semFiltro'] := ValType( _aFilters[len(_aFilters)] ) == 'L' .and. _aFilters[len(_aFilters)]
	oInf['ucm']     := AllTrim( SuperGetMv( 'MV_X_PNC12',, "" ) )
	oInf['ucr']     := AllTrim( U_JSLASTREV( cFilAnt ) )
	oInf['entCent'] := entCent()
	oInf['tpDoc']   := _cPedSol
	oInf['aviso']   := cSSAvEC
	cSSAvEC := ""

return oInf

/*/{Protheus.doc} ssCarga
Executa a análise (mesma rotina do F5 da interface clássica) e devolve todas as linhas da grade, os carrinhos e a
situação geral da análise
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param lExec, logical, .T. executa a análise; .F. só devolve os dados já carregados
@return object, oRet (JsonObject)
/*/
static function ssCarga( lExec )

	local oRet := JsonObject():New() as object

	default lExec := .T.

	if lExec
		Processa( {|lEnd| fLoadInf( , , @lEnd ) }, 'Aguarde!', 'Analisando dados do MRP...', .T. )
	endif
	ssRotIds()
	oRet['dados'] := ssLinhas()
	oRet['carts'] := ssCarts()
	oRet['info']  := ssInfo()

return oRet

/*/{Protheus.doc} ssRotIds
Atualiza o mapa de rótulos (IDs) por produto das filiais analisadas, enviado à página em cada linha da grade
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
/*/
static function ssRotIds()

	if ValType( oSSRot ) == 'J'
		FreeObj( oSSRot )
	endif
	oSSRot := U_JSROTIDS( rotFilSB1() )

return Nil

/*/{Protheus.doc} ssResp
Resposta padrão das ações que alteram produtos: as linhas alteradas da grade (ou todas) e os carrinhos
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param aCods, array, códigos dos produtos alterados (vazio = todos)
@param cMsg, character, (opcional) mensagem de sucesso para a página
@return object, oRet (JsonObject)
/*/
static function ssResp( aCods, cMsg )

	local oRet := JsonObject():New() as object

	default aCods := {}
	default cMsg  := ""

	oRet['dados'] := ssLinhas( aCods )
	oRet['parcial'] := len( aCods ) > 0
	oRet['carts'] := ssCarts()
	oRet['msg']   := cMsg
	if ! Empty( cSSAvEC )
		oRet['aviso'] := cSSAvEC
		cSSAvEC := ""
	endif

return oRet

/*/{Protheus.doc} ssSync
Copia a linha da grade (aColPro) para o vetor completo da análise (aFullPro), que é a base dos filtros e das
recargas parciais
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param nLin, numeric, linha de aColPro
/*/
static function ssSync( nLin )

	local nFul := 0 as numeric

	if nLin > 0 .and. nLin <= len( aColPro )
		nFul := aScan( aFullPro, {|x| x[nPosPrd] == aColPro[nLin][nPosPrd] } )
		if nFul > 0
			aFullPro[nFul] := aClone( aColPro[nLin] )
		endif
	endif

return Nil

/*/{Protheus.doc} ssRestaur
Processo de compra salvo ("Continuar mais tarde"): restaura filtros, filtro por IA, rótulos, filiais e carrinhos
(mesma recuperação da interface clássica) ou descarta o arquivo salvo
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { restaurar: .T./.F. }
@return object, oRet (JsonObject) - filtros e filiais restaurados
/*/
static function ssRestaur( oPay )

	local oRet    := JsonObject():New() as object
	local aIASav  := {} as array
	local aRotSav := {} as array

	lFilFirst := .F.
	if File( U_JSPATHSV() )
		if ValType( oPay['restaurar'] ) == 'L' .and. oPay['restaurar']
			_aFilters := loadSaved( 'filters' )
			aIASav    := loadSaved( 'filtro_ia' )
			if len( aIASav ) == 2 .and. iaAtiva()
				cAITexto := aIASav[1]
				cAIWhere := aIASav[2]
			endif
			aRotSav := loadSaved( 'rotulos' )
			if len( aRotSav ) == 3 .and. ValType( aRotSav[1] ) == 'L' .and. ValType( aRotSav[2] ) == 'A' .and. ValType( aRotSav[3] ) == 'L'
				aFilRot := aRotSav
			endif
			_aFil   := loadSaved( 'filiais' )
			aCarCom := loadSaved( 'carrinho' )
			aEval( aCarCom, {|x| checkForn( x[carPos('C7_FORNECE')], x[carPos('C7_LOJA')] ) } )
			aCarFil := loadSaved( 'carrinho_filial' )
			if entCent()
				cenCar()
			endif
			oRet['restaurado'] := .T.
		else
			fErase( U_JSPATHSV() )
			oRet['restaurado'] := .F.
		endif
	endif
	oRet['info'] := ssInfo()

return oRet

/*/{Protheus.doc} ssFiltro
Filtro tradicional de seleção de produtos (nome, tipos, fornecedor, grupo, produto, grupo de preço e rótulos):
grava os filtros no processo salvo, descarta o filtro por IA e executa a análise. Com "vazio" (filtro cancelado
depois do "Limpar tudo" ou na abertura da rotina), a grade fica limpa sem pesquisar os produtos
@type function
@version 28.0004
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, filtros informados na página e, opcionalmente, vazio = .T.
@return object, oRet (JsonObject)
/*/
static function ssFiltro( oPay )

	local oRot   as object
	local aIds   := {} as array
	local nX     := 0 as numeric
	local lVazio := ValType( oPay['vazio'] ) == 'L' .and. oPay['vazio'] as logical

	_aFilters[1] := PadR( Upper( ssTxtIn( oPay['nome'] ) ), 200, ' ' )
	_aFilters[2] := PadR( Upper( ssTxtIn( oPay['tipos'] ) ), 200, ' ' )
	_aFilters[3] := PadR( Upper( ssTxtIn( oPay['forn'] ) ), TAMSX3('A2_COD')[1], ' ' )
	_aFilters[4] := PadR( Upper( ssTxtIn( oPay['grupo'] ) ), TAMSX3(cFdGroup)[1], ' ' )
	_aFilters[5] := PadR( Upper( ssTxtIn( oPay['prod'] ) ), TAMSX3('B1_COD')[1], ' ' )
	_aFilters[6] := PadR( Upper( ssTxtIn( oPay['loja'] ) ), TAMSX3('A2_LOJA')[1], ' ' )
	if SB1->( FieldPos( 'B1_XGPTP' ) ) > 0
		_aFilters[7] := PadR( Upper( ssTxtIn( oPay['gptp'] ) ), TAMSX3('B1_XGPTP')[1], ' ' )
	endif
	// Grade limpa sem pesquisa: mesma trava do Cancelar do filtro da interface clássica (a leitura dos produtos em
	// U_JSQRYINF não traz registros) até o usuário aplicar um novo filtro
	_aFilters[len(_aFilters)] := lVazio

	oRot := oPay['rot']
	if ValType( oRot ) == 'J'
		if ValType( oRot['ids'] ) == 'A'
			for nX := 1 to len( oRot['ids'] )
				aAdd( aIds, ssNum( oRot['ids'][nX] ) )
			next nX
		endif
		aFilRot := { ValType( oRot['todos'] ) != 'L' .or. oRot['todos'], aIds, ValType( oRot['sem'] ) != 'L' .or. oRot['sem'] }
	endif

	// Filtro tradicional substitui o filtro por IA
	cAITexto := ""
	cAIWhere := ""
	saveData( 'filters', _aFilters )
	saveData( 'filtro_ia' )
	saveData( 'rotulos' )

return ssCarga( .T. )

/*/{Protheus.doc} ssIAInt
Filtro por IA (MV_X_PNC21): interpreta a descrição digitada (U_JSAIFLT) e devolve o entendimento para a página
confirmar. A expressão validada fica guardada no servidor e só ela é aplicada (a página nunca envia SQL)
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { texto }
@return object, oRet (JsonObject)
/*/
static function ssIAInt( oPay )

	local oRet   := JsonObject():New() as object
	local cTexto := AllTrim( ssTxtIn( oPay['texto'] ) ) as character
	local cTipos := "" as character

	if ValType( oSSIA ) == 'J'
		FreeObj( oSSIA )
	endif
	oSSIA := Nil

	if ! iaAtiva()
		oRet['__erro'] := 'O filtro por IA não está habilitado nesta filial (parâmetro MV_X_PNC21).'
	elseif Empty( cTexto )
		oRet['__erro'] := 'Descreva o filtro desejado antes de confirmar.'
	else
		oSSIA := U_JSAIFLT( cTexto )
		if ValType( oSSIA ) != 'J'
			oSSIA := Nil
			oRet['__erro'] := 'Não foi possível interpretar a descrição. Tente descrever de outra forma.'
		else
			cTipos := oSSIA['tipos']
			if Empty( cTipos )
				cTipos := AllTrim( aConfig[21] )
			endif
			oSSIA['_texto'] := cTexto
			oSSIA['_tipos'] := cTipos
			oRet['explicacao'] := oSSIA['explicacao']
			oRet['fornome']    := oSSIA['fornome']
			oRet['tipos']      := cTipos
			oRet['where']      := oSSIA['where']
		endif
	endif

return oRet

/*/{Protheus.doc} ssIAApl
Aplica o último filtro por IA interpretado (mesmo preenchimento dos filtros da interface clássica) e executa a
análise
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@return object, oRet (JsonObject)
/*/
static function ssIAApl()

	local oRet as object

	if ValType( oSSIA ) != 'J'
		oRet := JsonObject():New()
		oRet['__erro'] := 'Interprete o filtro antes de aplicá-lo.'
	else
		_aFilters[1] := Space( 200 )
		_aFilters[2] := PadR( oSSIA['_tipos'], 200, ' ' )
		_aFilters[3] := PadR( oSSIA['fornecedor'], TAMSX3('A2_COD')[1], ' ' )
		_aFilters[4] := Space( TAMSX3(cFdGroup)[1] )
		_aFilters[5] := Space( TAMSX3('B1_COD')[1] )
		_aFilters[6] := PadR( oSSIA['loja'], TAMSX3('A2_LOJA')[1], ' ' )
		if SB1->( FieldPos( 'B1_XGPTP' ) ) > 0
			_aFilters[7] := Space( TAMSX3('B1_XGPTP')[1] )
		endif
		_aFilters[len(_aFilters)] := .F.
		cAITexto := oSSIA['_texto']
		cAIWhere := oSSIA['where']
		saveData( 'filters', _aFilters )
		saveData( 'filtro_ia' )
		oRet := ssCarga( .T. )
	endif

return oRet

/*/{Protheus.doc} ssPerfil
Troca o perfil de cálculo da análise e recalcula a sugestão em memória (mesma rotina da troca no combo da
interface clássica)
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { id }
@return object, oRet (JsonObject)
/*/
static function ssPerfil( oPay )

	local oRet as object
	local cId  := AllTrim( ssTxtIn( oPay['id'] ) ) as character

	if Empty( U_JSPFLFRM( cId ) )
		oRet := JsonObject():New()
		oRet['__erro'] := 'O perfil de cálculo '+ cId +' não existe ou está sem fórmula.'
	else
		cPerfil := cId
		hFormula := Nil
		pflTroca()
		oRet := ssCarga( .F. )
	endif

return oRet

/*/{Protheus.doc} ssFiliais
Filiais da análise (compra multi-filial): grava a escolha nas preferências do usuário e no processo salvo e
executa a análise
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { fils: [códigos] }
@return object, oRet (JsonObject)
/*/
static function ssFiliais( oPay )

	local oRet    as object
	local aFilEmp := getFilData( {} ) as array
	local aSel    := {} as array
	local nPos    := 0 as numeric
	local nX      := 0 as numeric

	if ValType( oPay['fils'] ) == 'A'
		for nX := 1 to len( oPay['fils'] )
			nPos := aScan( aFilEmp, {|x| AllTrim( x[2] ) == AllTrim( ssTxtIn( oPay['fils'][nX] ) ) } )
			if nPos > 0
				aAdd( aSel, aFilEmp[nPos][2] )
			endif
		next nX
	endif

	if len( aSel ) == 0
		oRet := JsonObject():New()
		oRet['__erro'] := 'Selecione pelo menos uma filial para a análise.'
	else
		_aFil := aSel
		filPrefSv( _aFil )
		saveData()
		oRet := ssCarga( .T. )
	endif

return oRet

/*/{Protheus.doc} ssMarcar
Marca ou desmarca o produto para compra (carrinho do fornecedor) ou produção (PA), com as mesmas regras da
marcação da interface clássica. As validações que abririam mensagens são feitas antes e devolvidas à página
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { cod, on }
@return object, oRet (JsonObject)
/*/
static function ssMarcar( oPay )

	local oRet  as object
	local cProd := ssTxtIn( oPay['cod'] ) as character
	local nLin  := ssPosic( cProd ) as numeric
	local lOn   := .T. as logical
	local cErro := "" as character

	if ValType( oPay['on'] ) == 'L'
		lOn := oPay['on']
	endif

	if nLin == 0
		cErro := 'O produto '+ AllTrim( cProd ) +' não está na análise.'
	elseif aColPro[nLin][nPosChk] != lOn
		cErro := ssMarcVal( nLin, lOn )
		if Empty( cErro )
			fMarkPro()
			ssSync( nLin )
		endif
	endif

	if Empty( cErro )
		oRet := ssResp( { cProd } )
	else
		oRet := JsonObject():New()
		oRet['__erro'] := cErro
		if 'fornecedor' $ cErro
			oRet['abre'] := 'fornecedores'
		endif
	endif

return oRet

/*/{Protheus.doc} ssMarcVal
Validações da marcação do produto feitas antes de fMarkPro (que abriria mensagens na tela): quantidade a comprar
maior que zero e fornecedor definido quando o documento gerado é pedido de compra
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param nLin, numeric, linha de aColPro
@param lOn, logical, .T. = marcar
@return character, cErro - vazio quando a marcação pode seguir
/*/
static function ssMarcVal( nLin, lOn )

	local cErro := "" as character

	if lOn
		if ! aColPro[nLin][nPosNec] > 0
			cErro := 'A quantidade a ser comprada/produzida do produto '+ AllTrim( aColPro[nLin][nPosPrd] ) +' é zero. '+;
					 'Informe a quantidade antes de enviá-lo ao carrinho.'
		elseif ( Empty( aColPro[nLin][nPosFor] ) .or. Empty( aColPro[nLin][nPosLoj] ) ) .and. _cPedSol == '1' .and. ! U_JSISPA( aColPro[nLin][nPosPrd] )
			cErro := 'Não é possível enviar o produto ao carrinho sem antes definir o fornecedor. Escolha um dos '+;
					 'fornecedores vinculados ao produto (F4) e tente novamente.'
		endif
	endif

return cErro

/*/{Protheus.doc} ssMarcaT
Marca (ou desmarca) de uma vez os produtos informados pela página com sugestão de compra/produção, como a marcação
de todos da interface clássica (a confirmação é feita na página)
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { cods: [códigos], on }
@return object, oRet (JsonObject) - quantidade marcada e produtos sem fornecedor
/*/
static function ssMarcaT( oPay )

	local oRet  as object
	local aCods := {} as array
	local lOn   := .T. as logical
	local nLin  := 0 as numeric
	local nOk   := 0 as numeric
	local nSem  := 0 as numeric
	local nX    := 0 as numeric

	if ValType( oPay['on'] ) == 'L'
		lOn := oPay['on']
	endif

	if ValType( oPay['cods'] ) == 'A'
		ProcRegua( len( oPay['cods'] ) )
		for nX := 1 to len( oPay['cods'] )
			nLin := ssPosic( ssTxtIn( oPay['cods'][nX] ) )
			if nLin > 0 .and. aColPro[nLin][nPosChk] != lOn
				if Empty( ssMarcVal( nLin, lOn ) )
					fMarkPro()
					ssSync( nLin )
					aAdd( aCods, aColPro[nLin][nPosPrd] )
					nOk++
				else
					nSem++
				endif
			endif
		next nX
	endif

	oRet := ssResp( aCods )
	oRet['n']   := nOk
	oRet['sem'] := nSem

return oRet

/*/{Protheus.doc} ssEditar
Edição de célula da grade pela página: aplica as mesmas travas da edição da interface clássica (U_PCOMPRE) e grava
pela mesma validação (U_PCOMVLD), com o campo informado pela página. Estoque mínimo/máximo recebe as respostas
já dadas na página (filial atual ou filiais selecionadas e confirmação de outras filiais afetadas)
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { cod, campo, valor, mmOpc, mmCont }
@return object, oRet (JsonObject)
/*/
static function ssEditar( oPay )

	local oRet   as object
	local cProd  := ssTxtIn( oPay['cod'] ) as character
	local cCampo := Upper( AllTrim( ssTxtIn( oPay['campo'] ) ) ) as character
	local nLin   := ssPosic( cProd ) as numeric
	local nCol   := 0 as numeric
	local nTam   := 0 as numeric
	local cErro  := "" as character
	local cTipo  := "" as character
	local lOk    := .T. as logical
	local xAnt
	local xNovo

	if nLin == 0
		cErro := 'O produto '+ AllTrim( cProd ) +' não está na análise.'
	else
		nCol := gtMain( cCampo )
		if nCol <= 2 .or. aScan( aHeaPro, {|x| AllTrim( x[17] ) == cCampo .and. x[8] } ) == 0
			cErro := 'O campo '+ cCampo +' não pode ser alterado na grade.'
		endif
	endif

	// Travas da edição (U_PCOMPRE)
	if Empty( cErro )
		if cCampo == 'NECCOMP' .and. ! ( ( len( _aFil ) == 1 .and. _aFil[1] == cFilAnt ) .or. entCent() )
			cErro := 'Com mais de uma filial na análise, a quantidade é ajustada filial por filial.'
		elseif cCampo == 'QTDBLOQ' .and. ! ( len( _aFil ) == 1 .and. _aFil[1] == cFilAnt .and. aColPro[nLin][nPosBlq] > 0 )
			cErro := 'A quantidade bloqueada só pode ser alterada na filial de acesso e quando há pedidos aguardando aprovação.'
		elseif cCampo == 'PRCVEN' .and. ! ( RetCodUsr() $ AllTrim( SuperGetMv( 'MV_X_PNC15',, '000000' ) ) .or. FWIsAdmin() )
			cErro := 'Seu usuário não tem permissão para alterar o preço de venda (parâmetro MV_X_PNC15).'
		endif
	endif

	if Empty( cErro )
		xAnt  := aColPro[nLin][nCol]
		cTipo := ValType( xAnt )
		if cTipo == 'N'
			xNovo := ssNum( oPay['valor'] )
			if xNovo < 0
				cErro := 'Informe um número válido (zero ou maior).'
			endif
		elseif cTipo == 'D'
			xNovo := StoD( StrTran( ssTxtIn( oPay['valor'] ), '-', '' ) )
		else
			nTam  := len( xAnt )
			xNovo := ssTxtIn( oPay['valor'] )
			if cCampo $ 'B1_DESC|B1_UM|A5_CODPRF|B1_XGPTP'
				xNovo := Upper( xNovo )
			endif
			if nTam > 0
				xNovo := PadR( xNovo, nTam )
			endif
		endif
	endif

	if Empty( cErro )
		if cCampo == 'QTDBLOQ'
			_nQtBlq := xAnt
		elseif cCampo $ 'B1_EMIN|B1_EMAX'
			_aMMAnt  := { aColPro[nLin][nPosPrd], cCampo, xAnt }
			_nMMOpc  := Int( ssNum( oPay['mmOpc'] ) )
			_lMMCont := ValType( oPay['mmCont'] ) == 'L' .and. oPay['mmCont']
		endif
		aColPro[nLin][nCol] := xNovo
		_cWebFld := cCampo
		lOk := U_PCOMVLD()
		_cWebFld := ""
		if ! lOk
			aColPro[nLin][nCol] := xAnt
			cErro := 'A alteração não foi aceita pela validação do campo.'
		else
			ssSync( nLin )
		endif
	endif

	if Empty( cErro )
		oRet := ssResp( { cProd } )
		if cCampo $ 'B1_DESC|B1_UM|LEADTIME|B1_LM|B1_QE|B1_LE'
			oRet['msg'] := 'Cadastro do produto '+ AllTrim( cProd ) +' atualizado.'
		endif
	else
		oRet := JsonObject():New()
		oRet['__erro'] := cErro
		if cCampo == 'NECCOMP' .and. 'filial por filial' $ cErro
			oRet['abre'] := 'qtdFil'
		endif
		if nLin > 0
			oRet['dados'] := ssLinhas( { cProd } )
			oRet['parcial'] := .T.
		endif
	endif

return oRet

/*/{Protheus.doc} ssMMInfo
Estoque mínimo/máximo com mais de uma filial na análise: depois da escolha feita na página (filial atual ou
filiais selecionadas), informa se a gravação também vai alterar filiais fora da escolha, com a mesma mensagem da
interface clássica, para a página pedir a confirmação antes de gravar
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { cod, campo, mmOpc }
@return object, oRet (JsonObject) - msg (vazia quando nenhuma outra filial é afetada)
/*/
static function ssMMInfo( oPay )

	local oRet    := JsonObject():New() as object
	local cProd   := ssTxtIn( oPay['cod'] ) as character
	local cCampo  := Upper( AllTrim( ssTxtIn( oPay['campo'] ) ) ) as character
	local nLin    := ssPosic( cProd ) as numeric
	local aFilDst := {} as array
	local lUsaInd := mmUsaInd() as logical

	if nLin == 0
		oRet['__erro'] := 'O produto '+ AllTrim( cProd ) +' não está na análise.'
	else
		if Int( ssNum( oPay['mmOpc'] ) ) == 2
			aFilDst := aClone( _aFil )
		else
			aFilDst := { cFilAnt }
		endif
		oRet['msg'] := mmExtMsg( cCampo, aColPro[nLin][nPosPrd], aFilDst, mmPlano( aColPro[nLin][nPosPrd], aFilDst, lUsaInd ), lUsaInd )
	endif

return oRet

/*/{Protheus.doc} ssQtdFil
Quantidades por filial (compra multi-filial com entrega distribuída): grava a quantidade de cada filial, soma o
total na grade e ajusta o carrinho, como a confirmação da tela Qtde x Filial da interface clássica
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { cod, valores: { filial: quantidade } }
@return object, oRet (JsonObject)
/*/
static function ssQtdFil( oPay )

	local oRet  as object
	local cProd := ssTxtIn( oPay['cod'] ) as character
	local nLin  := ssPosic( cProd ) as numeric
	local aIdx  := {} as array
	local cFil  := "" as character
	local nTot  := 0 as numeric
	local nVal  := 0 as numeric
	local nX    := 0 as numeric

	if nLin == 0 .or. ValType( oPay['valores'] ) != 'J'
		oRet := JsonObject():New()
		oRet['__erro'] := 'Produto ou quantidades inválidos.'
	else
		aIdx := idxProd( aColPro[nLin][nPosPrd] )
		for nX := 1 to len( aIdx )
			cFil := AllTrim( _aProdFil[aIdx[nX]][len(_aProdFil[aIdx[nX]])] )
			if oPay['valores']:hasProperty( cFil )
				nVal := Max( ssNum( oPay['valores'][cFil] ), 0 )
				_aProdFil[aIdx[nX]][nPosNec] := nVal
			endif
			nTot += _aProdFil[aIdx[nX]][nPosNec]
		next nX
		aColPro[nLin][nPosNec] := nTot
		updCarCom( aColPro[nLin][nPosPrd] )
		ssSync( nLin )
		saveData( 'carrinho', aCarCom, aHeaCar, .F. )
		saveData( 'carrinho_filial', aCarFil, aHeaCar )
		oRet := ssResp( { cProd }, 'Quantidades por filial aplicadas.' )
	endif

return oRet

/*/{Protheus.doc} ssDesfaz
Volta a sugestão do produto ao valor calculado (descarta o ajuste manual), recalculando a necessidade consolidada
entre as filiais com o perfil em uso, e ajusta o carrinho
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { cod }
@return object, oRet (JsonObject)
/*/
static function ssDesfaz( oPay )

	local oRet  as object
	local cProd := ssTxtIn( oPay['cod'] ) as character
	local nLin  := ssPosic( cProd ) as numeric
	local aIdx  := {} as array
	local nX    := 0 as numeric

	if nLin == 0
		oRet := JsonObject():New()
		oRet['__erro'] := 'O produto '+ AllTrim( cProd ) +' não está na análise.'
	elseif nPosOri > 2 .and. aColPro[nLin][nPosOri] == 'E'
		oRet := JsonObject():New()
		oRet['__erro'] := 'A sugestão deste produto vem da análise reversa de estruturas: atualize a análise (F5) para recalculá-la.'
	else
		aIdx := idxProd( aColPro[nLin][nPosPrd] )
		for nX := 1 to len( aIdx )
			recFilNec( aIdx[nX] )
		next nX
		aColPro[nLin][nPosNec] := fGrpCalNec( aColPro[nLin][nPosPrd] )
		updCarCom( aColPro[nLin][nPosPrd] )
		if entCent()
			cenQtd( aColPro[nLin][nPosPrd], aColPro[nLin][nPosNec] )
		endif
		ssSync( nLin )
		oRet := ssResp( { cProd }, 'Sugestão recalculada.' )
	endif

return oRet

/*/{Protheus.doc} ssFornBus
Busca de fornecedores ativos pelo código ou pelo nome (para vincular outro fornecedor ao produto), sem os
fornecedores que são empresas do mesmo grupo econômico
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { texto }
@return object, oRet (JsonObject) - lista { forn, loja, nome, fantasia, lt }
/*/
static function ssFornBus( oPay )

	local oRet   := JsonObject():New() as object
	local oFor   as object
	local aLista := {} as array
	local cTexto := ssSqlTxt( ssTxtIn( oPay['texto'] ) ) as character
	local cSM0   := montaSM0() as character
	local cQuery := "" as character
	local cAlias := "" as character
	local nQtd   := 0 as numeric

	if len( cTexto ) >= 2
		cQuery := "SELECT A2.A2_COD, A2.A2_LOJA, A2.A2_NOME, A2.A2_NREDUZ "
		if SA2->( FieldPos( 'A2_X_LTIME' ) ) > 0
			cQuery += ", A2.A2_X_LTIME LTINF "
		else
			cQuery += ", 0 LTINF "
		endif
		cQuery += "FROM "+ RetSqlName( 'SA2' ) +" A2 "
		cQuery += "WHERE A2.A2_FILIAL = '"+ FWxFilial( 'SA2' ) +"' "
		cQuery += "  AND A2.A2_MSBLQL <> '1' "
		cQuery += "  AND ( A2.A2_COD LIKE '"+ cTexto +"%' OR UPPER( A2.A2_NOME ) LIKE '%"+ cTexto +"%' OR UPPER( A2.A2_NREDUZ ) LIKE '%"+ cTexto +"%' ) "
		if ! Empty( cSM0 )
			cQuery += "  AND A2.A2_COD NOT IN ( "+ cSM0 +" ) "
		endif
		cQuery += "  AND A2.D_E_L_E_T_ = ' ' "
		cQuery += "ORDER BY A2.A2_NOME "
		cAlias := MPSysOpenQuery( ChangeQuery( cQuery ) )
		while ! ( cAlias )->( EOF() ) .and. nQtd < 30
			oFor := JsonObject():New()
			oFor['forn']     := ( cAlias )->A2_COD
			oFor['loja']     := ( cAlias )->A2_LOJA
			oFor['nome']     := AllTrim( ( cAlias )->A2_NOME )
			oFor['fantasia'] := AllTrim( ( cAlias )->A2_NREDUZ )
			oFor['lt']       := ( cAlias )->LTINF
			aAdd( aLista, oFor )
			nQtd++
			( cAlias )->( DBSkip() )
		end
		( cAlias )->( DBCloseArea() )
	endif
	oRet['lista'] := aLista

return oRet

/*/{Protheus.doc} ssSqlTxt
Texto de busca digitado na página reduzido a caracteres seguros para a cláusula LIKE (letras, números, espaço,
ponto, hífen, barra e e-comercial), em maiúsculas
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param cTexto, character, texto digitado
@return character, cRet
/*/
static function ssSqlTxt( cTexto )

	local cRet := "" as character
	local cCar := "" as character
	local nX   := 0 as numeric

	cTexto := Upper( AllTrim( cTexto ) )
	for nX := 1 to Min( len( cTexto ), 40 )
		cCar := SubStr( cTexto, nX, 1 )
		if ( cCar >= 'A' .and. cCar <= 'Z' ) .or. ( cCar >= '0' .and. cCar <= '9' ) .or. cCar $ ' .-/&'
			cRet += cCar
		endif
	next nX

return AllTrim( cRet )

/*/{Protheus.doc} ssTrocaFor
Troca o fornecedor do produto pela página (escolha na aba Fornecedores ou na célula da grade): cria o vínculo
produto x fornecedor quando ainda não existe e aplica a mesma atualização da troca pelo F4 da interface clássica
(código no fornecedor, preço e lead time do novo fornecedor quando o preço não foi negociado, todas as filiais e o
carrinho). Se o produto já está no carrinho, os itens passam para o carrinho do novo fornecedor
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { cod, forn, loja }
@return object, oRet (JsonObject)
/*/
static function ssTrocaFor( oPay )

	local oRet    as object
	local cProd   := ssTxtIn( oPay['cod'] ) as character
	local cForn   := PadR( ssTxtIn( oPay['forn'] ), TAMSX3('A2_COD')[1] ) as character
	local cLoja   := PadR( ssTxtIn( oPay['loja'] ), TAMSX3('A2_LOJA')[1] ) as character
	local nLin    := ssPosic( cProd ) as numeric
	local cErro   := "" as character
	local cForAnt := "" as character
	local cLojAnt := "" as character
	local nX      := 0 as numeric

	if nLin == 0
		cErro := 'O produto '+ AllTrim( cProd ) +' não está na análise.'
	elseif ! ssForOk( cForn, cLoja )
		cErro := 'Fornecedor '+ AllTrim( cForn ) +'/'+ AllTrim( cLoja ) +' não encontrado ou bloqueado.'
	elseif cForn + cLoja == aColPro[nLin][nPosFor] + aColPro[nLin][nPosLoj]
		cErro := ""
	else
		cForAnt := aColPro[nLin][nPosFor]
		cLojAnt := aColPro[nLin][nPosLoj]

		// Vínculo produto x fornecedor (cria quando ainda não existe)
		updProFor( aColPro[nLin][nPosPrd], cForn, cLoja )

		aColPro[nLin][nPosFor] := cForn
		aColPro[nLin][nPosLoj] := cLoja
		aColPro[nLin][nPosCPF] := RetField( 'SA5', 1, FWxFilial('SA5') + cForn + cLoja + aColPro[nLin][nPosPrd], 'A5_CODPRF' )
		aEval( idxProd( aColPro[nLin][nPosPrd] ), {|x| _aProdFil[x][nPosFor] := cForn, _aProdFil[x][nPosLoj] := cLoja, _aProdFil[x][nPosCPF] := aColPro[nLin][nPosCPF] } )

		// Preço e lead time do novo fornecedor quando o preço não foi negociado (mesma regra do F4)
		if aColPro[nLin][nPosUlt] == aColPro[nLin][nPosNeg]
			aColPro[nLin][nPosUlt] := priceSupplier( aColPro[nLin][nPosPrd], cForn, cLoja )
			aColPro[nLin][nPosNeg] := aColPro[nLin][nPosUlt]
			aColPro[nLin][nPosLdT] := calcLt( aColPro[nLin][nPosPrd], cForn, cLoja )
			aEval( idxProd( aColPro[nLin][nPosPrd] ), {|x| _aProdFil[x][nPosNeg] := aColPro[nLin][nPosNeg], _aProdFil[x][nPosUlt] := aColPro[nLin][nPosUlt], _aProdFil[x][nPosLdT] := aColPro[nLin][nPosLdT] } )
		endif

		// Itens do produto no carrinho passam para o carrinho do novo fornecedor, com o preço em uso
		for nX := 1 to len( aCarCom )
			if aCarCom[nX][carPos('C7_PRODUTO')] == aColPro[nLin][nPosPrd]
				aCarCom[nX][carPos('C7_FORNECE')] := cForn
				aCarCom[nX][carPos('C7_LOJA')]    := cLoja
			endif
		next nX
		for nX := 1 to len( aCarFil )
			if aCarFil[nX][carPos('C7_PRODUTO')] == aColPro[nLin][nPosPrd]
				aCarFil[nX][carPos('C7_FORNECE')] := cForn
				aCarFil[nX][carPos('C7_LOJA')]    := cLoja
			endif
		next nX
		carPrc( aColPro[nLin][nPosPrd], aColPro[nLin][nPosNeg] )
		if ! Empty( cForAnt )
			checkForn( cForAnt, cLojAnt )
		endif
		checkForn( cForn, cLoja )
		ssSync( nLin )
		saveData( 'carrinho', aCarCom, aHeaCar, .F. )
		saveData( 'carrinho_filial', aCarFil, aHeaCar )
	endif

	if Empty( cErro )
		oRet := ssResp( { cProd }, 'Fornecedor do produto alterado.' )
	else
		oRet := JsonObject():New()
		oRet['__erro'] := cErro
	endif

return oRet

/*/{Protheus.doc} ssFornRem
Remove o vínculo do produto com um fornecedor (mesmo botão "Remover vínculo" da tela de fornecedores do F4). O
fornecedor em uso na análise não pode ser removido
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { cod, forn, loja }
@return object, oRet (JsonObject)
/*/
static function ssFornRem( oPay )

	local oRet  := JsonObject():New() as object
	local cProd := ssTxtIn( oPay['cod'] ) as character
	local cForn := PadR( ssTxtIn( oPay['forn'] ), TAMSX3('A2_COD')[1] ) as character
	local cLoja := PadR( ssTxtIn( oPay['loja'] ), TAMSX3('A2_LOJA')[1] ) as character
	local nLin  := ssPosic( cProd ) as numeric

	if nLin == 0
		oRet['__erro'] := 'O produto '+ AllTrim( cProd ) +' não está na análise.'
	elseif cForn + cLoja == aColPro[nLin][nPosFor] + aColPro[nLin][nPosLoj]
		oRet['__erro'] := 'Este é o fornecedor em uso na análise. Escolha outro fornecedor antes de remover o vínculo.'
	else
		updProFor( aColPro[nLin][nPosPrd], cForn, cLoja, .T. )
		oRet['msg'] := 'Vínculo removido.'
	endif

return oRet

/*/{Protheus.doc} ssF3
Pesquisa padrão (F3) de um campo da nova interface: abre a consulta padrão do Protheus definida no dicionário para o
campo (X3_F3; sem ela, a mesma consulta da interface clássica) e devolve o código do registro escolhido, com a loja e
a descrição quando houver. Se a consulta padrão falhar no ambiente (consulta do dicionário customizada, por
exemplo), devolve fallback para a página abrir a pesquisa própria do painel nos mesmos cadastros (ssF3Bus)
@type function
@version 28.0007
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { chave } - campo da página (cond, transpC, transpF, comprador, local, forn, prod, grupo, tipo, um)
@return object, oRet (JsonObject) - ok (.F. quando a pesquisa foi cancelada), valor, loja, desc; fallback, aviso e
pilha quando a consulta padrão falhou
/*/
static function ssF3( oPay )

	local oRet   := JsonObject():New() as object
	local aDef   := ssF3Def( AllTrim( ssTxtIn( oPay['chave'] ) ) ) as array
	local cF3    := "" as character
	local lPesq  := .F. as logical
	local lFalha := .F. as logical
	local oFalha as object
	local bErro  as codeblock
	local xF3

	oRet['ok'] := .F.
	if len( aDef ) == 0
		oRet['__erro'] := 'Pesquisa não disponível para este campo.'
	else
		// Consulta do dicionário para o campo; sem ela, a consulta padrão da interface clássica
		cF3 := aDef[2]
		if ! Empty( aDef[1] )
			xF3 := GetSX3Cache( aDef[1], 'X3_F3' )
			if ValType( xF3 ) == 'C' .and. ! Empty( AllTrim( xF3 ) )
				cF3 := AllTrim( xF3 )
			endif
		endif
		DBSelectArea( aDef[3] )
		bErro := ErrorBlock( {|oErr| oFalha := oErr, Break( oErr ) } )
		Begin Sequence
			lPesq := ConPad1( , , , cF3, , , .F. )
		Recover
			lFalha := .T.
		End Sequence
		ErrorBlock( bErro )
		if lFalha
			// A consulta padrão falhou neste ambiente: a página abre a pesquisa própria do painel e mostra o motivo nos
			// detalhes técnicos (o registro completo fica no log do servidor)
			oRet['fallback'] := .T.
			oRet['aviso']    := AllTrim( oFalha:Description )
			oRet['pilha']    := ssPilha( oFalha:ErrorStack )
			FWLogMsg( 'WARN', /*cTransactionId*/, 'SMARTSUPPLY', 'GMPAICOM', '', '03', 'Consulta padrão '+ cF3 +' falhou: '+;
					  AllTrim( oFalha:Description ) + CEOL + oFalha:ErrorStack )
		elseif lPesq .and. ! ( aDef[3] )->( EOF() )
			oRet['ok']    := .T.
			oRet['valor'] := AllTrim( ( aDef[3] )->( FieldGet( FieldPos( aDef[4] ) ) ) )
			oRet['loja']  := ""
			oRet['desc']  := ""
			if ! Empty( aDef[5] ) .and. ( aDef[3] )->( FieldPos( aDef[5] ) ) > 0
				oRet['loja'] := AllTrim( ( aDef[3] )->( FieldGet( FieldPos( aDef[5] ) ) ) )
			endif
			if ! Empty( aDef[6] ) .and. ( aDef[3] )->( FieldPos( aDef[6] ) ) > 0
				oRet['desc'] := AllTrim( ( aDef[3] )->( FieldGet( FieldPos( aDef[6] ) ) ) )
			endif
		endif
	endif

return oRet

/*/{Protheus.doc} ssF3Bus
Pesquisa própria do painel, usada quando a consulta padrão do Protheus falha no ambiente: busca no mesmo cadastro da
consulta (ssF3Def) pelo início do código ou por parte da descrição, na filial do cadastro, sem registros bloqueados,
com até 50 resultados. O texto digitado vai como parâmetro da consulta (FwExecStatement)
@type function
@version 28.0007
@author Jean Carlos Pandolfo Saggin
@since 02/12/2026
@param oPay, object, { chave, texto }
@return object, oRet (JsonObject) - lista { valor, loja, desc }
/*/
static function ssF3Bus( oPay )

	local oRet   := JsonObject():New() as object
	local oIte   as object
	local oExec  as object
	local aDef   := ssF3Def( AllTrim( ssTxtIn( oPay['chave'] ) ) ) as array
	local aLista := {} as array
	local cTexto := Upper( AllTrim( ssTxtIn( oPay['texto'] ) ) ) as character
	local cPref  := "" as character
	local cQuery := "" as character
	local cAlias := "" as character

	if len( aDef ) == 0
		oRet['__erro'] := 'Pesquisa não disponível para este campo.'
		return oRet
	endif

	// Tabela, campos e filtros vêm da definição fixa da pesquisa (ssF3Def); só o texto digitado é parâmetro
	DBSelectArea( aDef[3] )
	cPref  := SubStr( aDef[4], 1, At( '_', aDef[4] ) - 1 )
	cQuery := "SELECT "+ aDef[4] +" VALOR, "
	if ! Empty( aDef[5] )
		cQuery += aDef[5] +" LOJA, "
	else
		cQuery += "' ' LOJA, "
	endif
	cQuery += aDef[6] +" DESCRI FROM "+ RetSqlName( aDef[3] ) +" "
	cQuery += "WHERE "+ cPref +"_FILIAL = ? "
	cQuery += "  AND ( UPPER( "+ aDef[4] +" ) LIKE ? OR UPPER( "+ aDef[6] +" ) LIKE ? ) "
	if aDef[3] == 'SX5'
		cQuery += "  AND X5_TABELA = ? "
	endif
	if ( aDef[3] )->( FieldPos( cPref +'_MSBLQL' ) ) > 0
		cQuery += "  AND "+ cPref +"_MSBLQL <> '1' "
	endif
	cQuery += "  AND D_E_L_E_T_ = ' ' "
	cQuery += "ORDER BY "+ aDef[4]
	if ! Empty( aDef[5] )
		cQuery += ", "+ aDef[5]
	endif

	oExec := FwExecStatement():New( ChangeQuery( cQuery ) )
	oExec:SetString( 1, FWxFilial( aDef[3] ) )
	oExec:SetString( 2, cTexto +'%' )
	oExec:SetString( 3, '%'+ cTexto +'%' )
	if aDef[3] == 'SX5'
		oExec:SetString( 4, aDef[2] )
	endif
	cAlias := oExec:OpenAlias()
	while ! ( cAlias )->( EOF() ) .and. len( aLista ) < 50
		oIte := JsonObject():New()
		oIte['valor'] := AllTrim( ( cAlias )->VALOR )
		oIte['loja']  := AllTrim( ( cAlias )->LOJA )
		oIte['desc']  := AllTrim( ( cAlias )->DESCRI )
		aAdd( aLista, oIte )
		( cAlias )->( DBSkip() )
	end
	( cAlias )->( DBCloseArea() )
	oExec:Destroy()
	oRet['lista'] := aLista

return oRet

/*/{Protheus.doc} ssF3Def
Campos da nova interface com pesquisa padrão: campo do dicionário que define a consulta, consulta padrão da interface
clássica (usada quando o campo não tem consulta no dicionário), tabela posicionada pela consulta, campo de retorno,
campo de loja e campo de descrição
@type function
@version 28.0002
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param cChave, character, campo da página
@return array, aDef - { campo do dicionário, consulta padrão, tabela, retorno, loja, descrição } (vazio = sem pesquisa)
/*/
static function ssF3Def( cChave )

	local aDef := {} as array

	do case
	case cChave == 'cond'
		aDef := { 'C7_COND', 'SE4', 'SE4', 'E4_CODIGO', '', 'E4_DESCRI' }
	case cChave == 'transpC'
		aDef := { '', 'SA4', 'SA4', 'A4_COD', '', 'A4_NREDUZ' }
	case cChave == 'transpF'
		aDef := { '', 'SA2', 'SA2', 'A2_COD', 'A2_LOJA', 'A2_NREDUZ' }
	case cChave == 'comprador'
		aDef := { 'C1_CODCOMP', 'SY1', 'SY1', 'Y1_COD', '', 'Y1_NOME' }
	case cChave == 'local'
		aDef := { 'C7_LOCAL', 'NNR', 'NNR', 'NNR_CODIGO', '', 'NNR_DESCRI' }
	case cChave == 'forn'
		aDef := { '', 'SA2', 'SA2', 'A2_COD', 'A2_LOJA', 'A2_NREDUZ' }
	case cChave == 'prod'
		aDef := { 'A5_PRODUTO', 'SB1', 'SB1', 'B1_COD', '', 'B1_DESC' }
	case cChave == 'grupo' .and. cFdGroup == 'B1_GRUPO'
		aDef := { 'B1_GRUPO', 'SBM', 'SBM', 'BM_GRUPO', '', 'BM_DESC' }
	case cChave == 'tipo'
		aDef := { 'B1_TIPO', '02', 'SX5', 'X5_CHAVE', '', 'X5_DESCRI' }
	case cChave == 'um'
		aDef := { 'B1_UM', 'SAH', 'SAH', 'AH_UNIMED', '', 'AH_DESCPO' }
	endcase

return aDef

/*/{Protheus.doc} ssForOk
Indica se o fornecedor existe e não está bloqueado (sem a mensagem de ajuda de ExistCpo, que abriria na tela)
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param cForn, character, código do fornecedor
@param cLoja, character, loja do fornecedor
@return logical, lOk
/*/
static function ssForOk( cForn, cLoja )

	local lOk := .F. as logical

	DBSelectArea( 'SA2' )
	SA2->( DBSetOrder( 1 ) )
	if SA2->( DBSeek( FWxFilial( 'SA2' ) + cForn + cLoja ) )
		lOk := ! SA2->A2_MSBLQL == '1'
	endif

return lOk

/*/{Protheus.doc} ssCarPrep
Prepara o carrinho do fornecedor para a página com as mesmas variáveis e controles do carrinho da interface
clássica (fCarCom): dados do fornecedor no cabeçalho, filiais do carrinho e a grade do carrinho (MsNewGetDados)
no painel oculto, para que a geração do pedido/solicitação use a mesma rotina (fGrvPed)
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param cFor, character, código do fornecedor
@param cLoj, character, loja do fornecedor
@return logical, lOk - .F. quando o fornecedor não tem itens no carrinho
/*/
static function ssCarPrep( cFor, cLoj )

	local lOk      := .T. as logical
	local cFil     := "" as character
	local cPEPNC10 := "" as character
	local nX       := 0 as numeric

	if cSSCarK == cFor + cLoj .and. len( aSSCbo ) > 0
		return lOk
	endif

	aSSCbo := {}
	for nX := 1 to len( aCarFil )
		if aCarFil[nX][carPos('C7_FORNECE')] + aCarFil[nX][carPos('C7_LOJA')] == cFor + cLoj
			cFil := aCarFil[nX][len( aCarFil[nX] )]
			if aScan( aSSCbo, {|y| SubStr( y, 1, len( cFilAnt ) ) == cFil } ) == 0
				aAdd( aSSCbo, cFil +'='+ fName( cFil ) )
			endif
		endif
	next nX
	if len( aSSCbo ) == 0
		cSSCarK := ""
		return .F.
	endif
	aSort( aSSCbo )
	cSSCarK := cFor + cLoj
	cCbo    := SubStr( aSSCbo[1], 1, len( cFilAnt ) )

	cGetFor  := cFor
	cGetLoj  := cLoj
	dGetEmi  := Date()
	cGetCon  := RetField( 'SA2', 1, FWxFilial( 'SA2' ) + cGetFor + cGetLoj, 'A2_COND' )
	cGetMai  := RetField( 'SA2', 1, FWxFilial( 'SA2' ) + cGetFor + cGetLoj, 'A2_EMAIL' )
	cContat  := RetField( 'SA2', 1, FWxFilial( 'SA2' ) + cGetFor + cGetLoj, 'A2_CONTATO' )
	cGetCom  := Space( TAMSX3( 'Y1_COD' )[1] )
	cCboFrt  := 'C'
	nGetFre  := 0
	nPerFre  := 0
	nDescont := 0
	lPrice   := .T.
	cTransp  := RetField( 'SA2', 1, FWxFilial( 'SA2' ) + cGetFor + cGetLoj, 'A2_TRANSP' )
	cTransLj := ""

	// Ponto de entrada para customização da condição de pagamento (mesmo do carrinho clássico)
	if ExistBlock( 'PEPNC10' )
		cPEPNC10 := ExecBlock( 'PEPNC10', .F., .F., { cGetCon, cGetFor, cGetLoj, aCarFil, aHeaCar } )
		if ValType( cPEPNC10 ) == 'C' .and. ! Empty( cPEPNC10 )
			cGetCon := cPEPNC10
		endif
	endif
	cGetDes := RetField( 'SE4', 1, FWxFilial( 'SE4' ) + cGetCon, 'E4_DESCRI' )

	// Grade e combo de filiais do carrinho (ocultos), criados uma única vez e reaproveitados
	if ValType( oBrwCar ) != 'O'
		oBrwCar := MsNewGetDados():New( 0, 0, 1, 1, GD_UPDATE, "AllwaysTrue", "AllwaysTrue", "", aAltCar,, 999, "AllwaysTrue", "",;
										"AllwaysTrue", oSSPanO, aHeaCar, getCarrinho( cGetFor, cGetLoj, cCbo, aHeaCar ) )
	endif
	if ValType( oSSCbo ) != 'O'
		oSSCbo := TComboBox():New( 0, 0, {|u| if( PCount() > 0, cCbo := u, cCbo ) }, aSSCbo, 1, 1, oSSPanO,,;
								   {|| ssCarFil() },,,, .T.,,,,,,,,, 'cCbo' )
	else
		oSSCbo:SetItems( aSSCbo )
	endif
	ssCarSel( cCbo )

return lOk

/*/{Protheus.doc} ssCarFil
Troca da filial no combo oculto do carrinho: recarrega a grade do carrinho com os itens da filial e recalcula os
totais e rateios (mesma troca do combo do carrinho clássico)
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
/*/
static function ssCarFil()

	cCbo := SubStr( cCbo, 1, len( cFilAnt ) )
	alterFil( oBrwCar, cCbo, cGetFor, cGetLoj )
	ssChgCar()

return Nil

/*/{Protheus.doc} ssCarSel
Seleciona a filial no carrinho preparado (combo oculto e grade do carrinho)
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param cFil, character, filial
@return logical, lOk - .F. quando a filial não está no carrinho
/*/
static function ssCarSel( cFil )

	local nPos := aScan( aSSCbo, {|x| AllTrim( SubStr( x, 1, len( cFilAnt ) ) ) == AllTrim( cFil ) } ) as numeric

	if nPos > 0
		oSSCbo:Select( nPos )
		cCbo := SubStr( aSSCbo[nPos], 1, len( cFilAnt ) )
		alterFil( oBrwCar, cCbo, cGetFor, cGetLoj )
		ssChgCar()
	endif

return nPos > 0

/*/{Protheus.doc} ssChgCar
Recalcula os totais da filial em exibição no carrinho e rateia frete e desconto entre os itens, sincronizando
análise e carrinho (mesmos cálculos de fChgCar, sem depender do campo em edição na tela)
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
/*/
static function ssChgCar()

	local nX       := 0 as numeric
	local nValTot  := 0 as numeric
	local nFrete   := 0 as numeric
	local nPercent := 0 as numeric
	local nFreteIt := 0 as numeric
	local nValIPI  := 0 as numeric
	local nDescRat := 0 as numeric
	local nPercIte := 0 as numeric
	local nTam     := 0 as numeric

	nTotPed := 0
	nTot1UN := 0
	nTot2UN := 0
	if ValType( oBrwCar ) == 'O' .and. len( oBrwCar:aCols ) > 0
		nTam := len( oBrwCar:aHeader ) + 1
		for nX := 1 to len( oBrwCar:aCols )
			if ! oBrwCar:aCols[nX][nTam]
				nValTot += oBrwCar:aCols[nX][carPos('TOTAL')]
				nValIPI += Round( ( oBrwCar:aCols[nX][carPos('C7_IPI')] / 100 ) * oBrwCar:aCols[nX][carPos('TOTAL')], 2 )
				nTot1UN += oBrwCar:aCols[nX][carPos('QUANT')]
				nTot2UN += oBrwCar:aCols[nX][carPos('QTSEGUM')]
			endif
		next nX

		if carPos( 'C7_VALFRE' ) > 0
			if ! lPrice
				nPercent := nPerFre / 100
				nGetFre  := Round( nValTot * ( nPerFre / 100 ), 2 )
			elseif nValTot > 0
				nPercent := nGetFre / nValTot
				nPerFre  := Round( nPercent * 100, 2 )
			endif
			aEval( oBrwCar:aCols, {|x| nFreteIt := Round( x[carPos('TOTAL')] * nPercent, 2 ), x[carPos('C7_VALFRE')] := nFreteIt, nFrete += nFreteIt } )
			if nGetFre != nFrete
				oBrwCar:aCols[len(oBrwCar:aCols)][carPos('C7_VALFRE')] += nGetFre - nFrete
			endif
		endif

		if carPos( 'C7_VLDESC' ) > 0 .and. nValTot > 0
			nDescRat := 0
			for nX := 1 to len( oBrwCar:aCols )
				nPercIte := oBrwCar:aCols[nX][carPos('TOTAL')] / nValTot
				if nX == len( oBrwCar:aCols )
					oBrwCar:aCols[nX][carPos('C7_VLDESC')] := Round( nDescont - nDescRat, TAMSX3('C7_VLDESC')[2] )
				else
					oBrwCar:aCols[nX][carPos('C7_VLDESC')] := Round( nDescont * nPercIte, TAMSX3('C7_VLDESC')[2] )
				endif
				nDescRat += oBrwCar:aCols[nX][carPos('C7_VLDESC')]
			next nX
		endif

		nTotPed := nValTot + nValIPI + nGetFre - nDescont
		dataProdUpd( oBrwCar, cCbo )
		saveData( 'carrinho', aCarCom, aHeaCar, .F. )
		saveData( 'carrinho_filial', aCarFil, aHeaCar )
	endif

return Nil

/*/{Protheus.doc} ssCarKey
Separa o fornecedor e a loja da chave do carrinho enviada pela página e prepara o carrinho
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { key }
@return logical, lOk
/*/
static function ssCarKey( oPay )

	local cKey := ssTxtIn( oPay['key'] ) as character
	local nTF  := TAMSX3('A2_COD')[1] as numeric

	cKey := PadR( cKey, nTF + TAMSX3('A2_LOJA')[1] )

return ssCarPrep( SubStr( cKey, 1, nTF ), SubStr( cKey, nTF + 1 ) )

/*/{Protheus.doc} ssCarJs
Carrinho preparado para a página: cabeçalho (fornecedor, condição de pagamento, contato, frete, transportadora,
desconto, comprador) e, por filial, os itens e os totais calculados pela mesma regra do carrinho clássico
@type function
@version 28.0005
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@return object, oCar (JsonObject)
/*/
static function ssCarJs()

	local oCar    := JsonObject():New() as object
	local oCab    := JsonObject():New() as object
	local oFil    as object
	local oIte    as object
	local oTot    as object
	local oExt    as object
	local aExt    := ssCarExt() as array
	local aExtCol := {} as array
	local nZ      := 0 as numeric
	local aFils   := {} as array
	local aItens  := {} as array
	local cFilAtu := cCbo as character
	local cObs    := "" as character
	local nLinF   := 0 as numeric
	local nTam    := 0 as numeric
	local nX      := 0 as numeric
	local nY      := 0 as numeric
	local nItens  := 0 as numeric
	local nIPI    := 0 as numeric
	local nTotG   := 0 as numeric

	oCar['key']      := AllTrim( cSSCarK )
	oCar['forn']     := cGetFor
	oCar['loja']     := cGetLoj
	oCar['nome']     := AllTrim( RetField( 'SA2', 1, FWxFilial( 'SA2' ) + cGetFor + cGetLoj, 'A2_NOME' ) )
	oCar['fantasia'] := AllTrim( RetField( 'SA2', 1, FWxFilial( 'SA2' ) + cGetFor + cGetLoj, 'A2_NREDUZ' ) )
	oCar['tpDoc']    := _cPedSol
	oCar['entCent']  := entCent()
	oCar['usaFrete'] := carPos( 'C7_VALFRE' ) > 0
	oCar['usaTrCif'] := SC7->( FieldPos( 'C7_X_TRANS' ) ) > 0 .and. X3Uso( GetSX3Cache( 'C7_X_TRANS', 'X3_USADO' ) )
	oCar['usaTrFob'] := SC7->( FieldPos( 'C7_TRANSP' ) ) > 0 .and. SC7->( FieldPos( 'C7_TRANSLJ' ) ) > 0
	oCar['usaObs']   := carPos( 'C7OBSM' ) > 0
	oCar['usaSeg']   := carPos( 'QTSEGUM' ) > 0
	oCar['editaveis'] := aClone( aAltCar )
	// Campos acrescentados ou trocados no carrinho pelo ponto de entrada PEPNC01 (preenchidos pelo PEPNC02)
	for nZ := 1 to len( aExt )
		aAdd( aExtCol, ssCarCol( aExt[nZ] ) )
	next nZ
	oCar['extras'] := aExtCol

	oCab['emissao']   := ssDt( dGetEmi )
	oCab['cond']      := AllTrim( cGetCon )
	oCab['condDesc']  := AllTrim( RetField( 'SE4', 1, FWxFilial( 'SE4' ) + cGetCon, 'E4_DESCRI' ) )
	oCab['contato']   := AllTrim( cContat )
	oCab['email']     := AllTrim( cGetMai )
	oCab['comprador'] := AllTrim( cGetCom )
	oCab['frete']     := cCboFrt
	oCab['valFrete']  := nGetFre
	oCab['percFrete'] := nPerFre
	oCab['transp']    := AllTrim( cTransp )
	oCab['transLj']   := AllTrim( cTransLj )
	if cCboFrt == 'F'
		oCab['transNome'] := AllTrim( RetField( 'SA2', 1, FWxFilial( 'SA2' ) + cTransp + AllTrim( cTransLj ), 'A2_NREDUZ' ) )
	else
		oCab['transNome'] := AllTrim( RetField( 'SA4', 1, FWxFilial( 'SA4' ) + cTransp, 'A4_NREDUZ' ) )
	endif
	oCab['desconto']  := nDescont
	oCar['cab'] := oCab

	for nX := 1 to len( aSSCbo )
		ssCarSel( SubStr( aSSCbo[nX], 1, len( cFilAnt ) ) )
		oFil := JsonObject():New()
		oFil['fil']  := AllTrim( cCbo )
		oFil['nome'] := AllTrim( SubStr( aSSCbo[nX], At( '=', aSSCbo[nX] ) + 1 ) )
		aItens := {}
		nItens := 0
		nIPI   := 0
		nTam   := len( oBrwCar:aHeader ) + 1
		for nY := 1 to len( oBrwCar:aCols )
			if ! oBrwCar:aCols[nY][nTam]
				oIte := JsonObject():New()
				oIte['cod']    := AllTrim( oBrwCar:aCols[nY][carPos('C7_PRODUTO')] )
				oIte['desc']   := AllTrim( oBrwCar:aCols[nY][carPos('C7_DESCRI')] )
				oIte['um']     := AllTrim( oBrwCar:aCols[nY][carPos('C7_UM')] )
				oIte['qtd']    := oBrwCar:aCols[nY][carPos('QUANT')]
				oIte['preco']  := oBrwCar:aCols[nY][carPos('PRECO')]
				oIte['total']  := oBrwCar:aCols[nY][carPos('TOTAL')]
				oIte['ipi']    := oBrwCar:aCols[nY][carPos('C7_IPI')]
				oIte['entrega'] := ""
				if carPos( 'DATPRF' ) > 0
					oIte['entrega'] := ssDt( oBrwCar:aCols[nY][carPos('DATPRF')] )
				endif
				oIte['local'] := ""
				if carPos( 'C7_LOCAL' ) > 0
					oIte['local'] := AllTrim( oBrwCar:aCols[nY][carPos('C7_LOCAL')] )
				endif
				if carPos( 'QTSEGUM' ) > 0
					oIte['segUm']  := AllTrim( RetField( 'SB1', 1, FWxFilial( 'SB1' ) + oBrwCar:aCols[nY][carPos('C7_PRODUTO')], 'B1_SEGUM' ) )
					oIte['qtSeg']  := oBrwCar:aCols[nY][carPos('QTSEGUM')]
					oIte['valSeg'] := oBrwCar:aCols[nY][carPos('VALSEGUM')]
				endif
				cObs := ""
				if carPos( 'C7OBSM' ) > 0
					nLinF := aScan( aCarFil, {|x| x[len(x)] == cCbo .and. x[carPos('C7_PRODUTO')] == oBrwCar:aCols[nY][carPos('C7_PRODUTO')] .and.;
												  x[carPos('C7_FORNECE')] + x[carPos('C7_LOJA')] == cGetFor + cGetLoj } )
					if nLinF > 0
						cObs := AllTrim( cValToChar( aCarFil[nLinF][carPos('C7OBSM')] ) )
					endif
				endif
				oIte['obs'] := cObs
				oExt := JsonObject():New()
				for nZ := 1 to len( aExt )
					oExt[ AllTrim( aHeaCar[aExt[nZ]][2] ) ] := ssCarJv( oBrwCar:aCols[nY][aExt[nZ]] )
				next nZ
				oIte['x'] := oExt
				nItens += oBrwCar:aCols[nY][carPos('TOTAL')]
				nIPI   += Round( ( oBrwCar:aCols[nY][carPos('C7_IPI')] / 100 ) * oBrwCar:aCols[nY][carPos('TOTAL')], 2 )
				aAdd( aItens, oIte )
			endif
		next nY
		oTot := JsonObject():New()
		oTot['itens']    := nItens
		oTot['ipi']      := nIPI
		oTot['frete']    := 0
		if cCboFrt != 'S'
			oTot['frete'] := nGetFre
		endif
		oTot['desconto'] := nDescont
		oTot['total']    := nTotPed
		oTot['qtd1']     := nTot1UN
		oTot['qtd2']     := nTot2UN
		nTotG += nTotPed
		oFil['itens']  := aItens
		oFil['totais'] := oTot
		aAdd( aFils, oFil )
	next nX
	ssCarSel( cFilAtu )

	oCar['fils']  := aFils
	oCar['total'] := nTotG

return oCar

/*/{Protheus.doc} ssCarExt
Posições (no cabeçalho do carrinho) dos campos acrescentados ou trocados pelo ponto de entrada PEPNC01, ou seja, os
que não fazem parte do carrinho padrão (doHeadCar). Colunas de legenda (imagem) ficam de fora
@type function
@version 28.0005
@author Jean Carlos Pandolfo Saggin
@since 27/11/2026
@return array, aPos
/*/
static function ssCarExt()

	local aPad := { 'C7_PRODUTO', 'C7_DESCRI', 'C7_UM', 'QUANT', 'PRECO', 'TOTAL', 'DINICOM', 'DATPRF', 'C7_LOCAL',;
					'C7OBSM', 'C7_SEGUM', 'QTSEGUM', 'VALSEGUM', 'C7_CC', 'C7_IPI', 'C7_VLDESC', 'C7_FORNECE', 'C7_LOJA',;
					'C7_VALFRE' } as array
	local aPos := {} as array
	local nX   := 0 as numeric

	for nX := 1 to len( aHeaCar )
		if aScan( aPad, {|x| x == AllTrim( cValToChar( aHeaCar[nX][2] ) ) } ) == 0 .and.;
		   ! '@BMP' $ Upper( cValToChar( aHeaCar[nX][3] ) )
			aAdd( aPos, nX )
		endif
	next nX

return aPos

/*/{Protheus.doc} ssCarCol
Definição de um campo customizado do carrinho para a página: identificador, título, tipo, tamanho, decimais, se é
editável e as opções do dicionário (X3_CBOX), quando houver
@type function
@version 28.0005
@author Jean Carlos Pandolfo Saggin
@since 27/11/2026
@param nPos, numeric, posição do campo no cabeçalho do carrinho
@return object, oCol (JsonObject)
/*/
static function ssCarCol( nPos )

	local oCol := JsonObject():New() as object
	local oOpc as object
	local aHdr := aHeaCar[nPos] as array
	local aOpc := {} as array
	local aBox := {} as array
	local cCpo := AllTrim( cValToChar( aHdr[2] ) ) as character
	local cBox := "" as character
	local nX   := 0 as numeric

	oCol['id']  := cCpo
	oCol['t']   := AllTrim( cValToChar( aHdr[1] ) )
	oCol['tp']  := 'C'
	oCol['tam'] := 0
	oCol['dec'] := 0
	if len( aHdr ) >= 8 .and. ValType( aHdr[8] ) == 'C' .and. ! Empty( aHdr[8] )
		oCol['tp'] := AllTrim( aHdr[8] )
	endif
	if len( aHdr ) >= 4 .and. ValType( aHdr[4] ) == 'N'
		oCol['tam'] := aHdr[4]
	endif
	if len( aHdr ) >= 5 .and. ValType( aHdr[5] ) == 'N'
		oCol['dec'] := aHdr[5]
	endif
	oCol['ed'] := aScan( aAltCar, {|x| AllTrim( x ) == cCpo } ) > 0

	// Opções do dicionário no formato 1=Sim;2=Não (lista dinâmica, iniciada por #, não é tratada)
	if len( aHdr ) >= 11 .and. ValType( aHdr[11] ) == 'C'
		cBox := AllTrim( aHdr[11] )
	endif
	if ! Empty( cBox ) .and. Left( cBox, 1 ) != '#'
		aBox := StrTokArr( cBox, ';' )
		for nX := 1 to len( aBox )
			if At( '=', aBox[nX] ) > 0
				oOpc := JsonObject():New()
				oOpc['v'] := AllTrim( SubStr( aBox[nX], 1, At( '=', aBox[nX] ) - 1 ) )
				oOpc['t'] := AllTrim( SubStr( aBox[nX], At( '=', aBox[nX] ) + 1 ) )
				aAdd( aOpc, oOpc )
			endif
		next nX
	endif
	oCol['opc'] := aOpc

return oCol

/*/{Protheus.doc} ssCarJv
Valor de um campo customizado do carrinho para a página (datas como aaaa-mm-dd e textos sem espaços à direita)
@type function
@version 28.0005
@author Jean Carlos Pandolfo Saggin
@since 27/11/2026
@param xVal, variant, valor do campo no carrinho
@return variant, xRet
/*/
static function ssCarJv( xVal )

	local xRet := xVal

	if ValType( xVal ) == 'D'
		xRet := ssDt( xVal )
	elseif ValType( xVal ) == 'C'
		xRet := AllTrim( xVal )
	elseif ValType( xVal ) == 'U'
		xRet := ""
	endif

return xRet

/*/{Protheus.doc} ssCarCnv
Converte o valor informado na página para o tipo do campo customizado do carrinho (número, data, lógico ou texto no
tamanho do campo)
@type function
@version 28.0005
@author Jean Carlos Pandolfo Saggin
@since 27/11/2026
@param nPos, numeric, posição do campo no cabeçalho do carrinho
@param xIn, variant, valor recebido da página
@return variant, xRet
/*/
static function ssCarCnv( nPos, xIn )

	local oCol  := ssCarCol( nPos ) as object
	local cTipo := oCol['tp'] as character
	local cPict := "" as character
	local cAux  := "" as character
	local xRet

	if len( aHeaCar[nPos] ) >= 3
		cPict := Upper( AllTrim( cValToChar( aHeaCar[nPos][3] ) ) )
	endif

	do case
	case cTipo == 'N'
		xRet := Round( ssNum( xIn ), oCol['dec'] )
	case cTipo == 'D'
		xRet := StoD( StrTran( ssTxtIn( xIn ), '-', '' ) )
	case cTipo == 'L'
		if ValType( xIn ) == 'L'
			xRet := xIn
		else
			cAux := Upper( AllTrim( ssTxtIn( xIn ) ) )
			xRet := aScan( { 'T', '.T.', 'S', 'SIM', '1', 'TRUE' }, {|x| x == cAux } ) > 0
		endif
	otherwise
		xRet := ssTxtIn( xIn )
		if '@!' $ cPict
			xRet := Upper( xRet )
		endif
		if cTipo == 'C' .and. oCol['tam'] > 0
			xRet := PadR( xRet, oCol['tam'] )
		endif
	endcase
	FreeObj( oCol )

return xRet

/*/{Protheus.doc} ssCarOpc
Confere se o valor informado para um campo customizado do carrinho está entre as opções do dicionário (campos sem
lista de opções aceitam qualquer valor; vazio é sempre aceito)
@type function
@version 28.0005
@author Jean Carlos Pandolfo Saggin
@since 27/11/2026
@param nPos, numeric, posição do campo no cabeçalho do carrinho
@param xVal, variant, valor já convertido
@return logical, lOk
/*/
static function ssCarOpc( nPos, xVal )

	local oCol := ssCarCol( nPos ) as object
	local cVal := AllTrim( cValToChar( xVal ) ) as character
	local lOk  := .T. as logical
	local nX   := 0 as numeric

	if len( oCol['opc'] ) > 0 .and. ! Empty( cVal )
		lOk := .F.
		for nX := 1 to len( oCol['opc'] )
			if oCol['opc'][nX]['v'] == cVal
				lOk := .T.
			endif
		next nX
	endif
	FreeObj( oCol )

return lOk

/*/{Protheus.doc} ssCarAbre
Abre o carrinho do fornecedor na página
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { key }
@return object, oRet (JsonObject)
/*/
static function ssCarAbre( oPay )

	local oRet := JsonObject():New() as object

	cSSCarK := ""
	if ssCarKey( oPay )
		oRet['carrinho'] := ssCarJs()
	else
		oRet['__erro'] := 'Este fornecedor não tem itens no carrinho.'
	endif

return oRet

/*/{Protheus.doc} ssCarLin
Seleciona a filial do carrinho e posiciona a grade do carrinho no item do produto
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param cFil, character, filial
@param cProd, character, código do produto
@return numeric, nLin - linha do item na grade do carrinho (zero quando não encontrado)
/*/
static function ssCarLin( cFil, cProd )

	local nLin := 0 as numeric

	if ssCarSel( cFil )
		nLin := aScan( oBrwCar:aCols, {|x| AllTrim( x[carPos('C7_PRODUTO')] ) == AllTrim( cProd ) } )
		if nLin > 0
			oBrwCar:nAt := nLin
		endif
	endif

return nLin

/*/{Protheus.doc} ssCarItem
Alteração de um item do carrinho pela página (quantidade, preço, total, entrega, armazém, IPI, segunda unidade,
observação e campos customizados do ponto de entrada PEPNC01), com os mesmos cálculos da edição do carrinho clássico
(U_FMANCAR)
@type function
@version 28.0005
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { key, fil, cod, campo, valor, ipiPadrao }
@return object, oRet (JsonObject)
/*/
static function ssCarItem( oPay )

	local oRet   := JsonObject():New() as object
	local cCampo := Upper( AllTrim( ssTxtIn( oPay['campo'] ) ) ) as character
	local cProd  := ssTxtIn( oPay['cod'] ) as character
	local cFil   := ssTxtIn( oPay['fil'] ) as character
	local nLin   := 0 as numeric
	local nLinF  := 0 as numeric
	local nVal   := 0 as numeric
	local nQtd   := 0 as numeric
	local aLin   := {} as array
	local xVal

	if ! ssCarKey( oPay )
		oRet['__erro'] := 'Carrinho não encontrado.'
		return oRet
	endif
	nLin := ssCarLin( cFil, cProd )
	if nLin == 0
		oRet['__erro'] := 'Item não encontrado no carrinho desta filial.'
		return oRet
	endif
	aLin := oBrwCar:aCols[nLin]

	if cCampo == 'OBS'
		if carPos( 'C7OBSM' ) > 0
			nLinF := aScan( aCarFil, {|x| x[len(x)] == cCbo .and. x[carPos('C7_PRODUTO')] == aLin[carPos('C7_PRODUTO')] .and.;
										  x[carPos('C7_FORNECE')] + x[carPos('C7_LOJA')] == cGetFor + cGetLoj } )
			if nLinF > 0
				aCarFil[nLinF][carPos('C7OBSM')] := ssTxtIn( oPay['valor'] )
				saveData( 'carrinho_filial', aCarFil, aHeaCar )
			endif
		endif
	elseif aScan( aAltCar, {|x| AllTrim( x ) == cCampo } ) == 0 .or. carPos( cCampo ) == 0
		oRet['__erro'] := 'O campo '+ cCampo +' não pode ser alterado no carrinho.'
		return oRet
	elseif aScan( ssCarExt(), carPos( cCampo ) ) > 0
		// Campo do ponto de entrada PEPNC01: convertido conforme o tipo e guardado também no carrinho da filial, para não
		// se perder quando o carrinho é recarregado (o PEPNC02 ainda pode recalculá-lo, como no carrinho clássico)
		xVal := ssCarCnv( carPos( cCampo ), oPay['valor'] )
		if ! ssCarOpc( carPos( cCampo ), xVal )
			oRet['__erro'] := 'Opção inválida para o campo '+ AllTrim( cValToChar( aHeaCar[carPos(cCampo)][1] ) ) +'.'
			return oRet
		endif
		aLin[carPos(cCampo)] := xVal
		nLinF := aScan( aCarFil, {|x| x[len(x)] == cCbo .and. x[carPos('C7_PRODUTO')] == aLin[carPos('C7_PRODUTO')] .and.;
									  x[carPos('C7_FORNECE')] + x[carPos('C7_LOJA')] == cGetFor + cGetLoj } )
		if nLinF > 0
			aCarFil[nLinF][carPos(cCampo)] := xVal
		endif
	elseif cCampo == 'DATPRF'
		aLin[carPos('DATPRF')] := StoD( StrTran( ssTxtIn( oPay['valor'] ), '-', '' ) )
		if Empty( aLin[carPos('DATPRF')] ) .or. aLin[carPos('DATPRF')] < dGetEmi
			oRet['__erro'] := 'Informe uma data de entrega igual ou posterior à emissão.'
			return oRet
		endif
	elseif cCampo == 'C7_LOCAL'
		aLin[carPos('C7_LOCAL')] := PadR( Upper( ssTxtIn( oPay['valor'] ) ), len( aLin[carPos('C7_LOCAL')] ) )
		if ! Empty( aLin[carPos('C7_LOCAL')] ) .and. Empty( RetField( 'NNR', 1, FWxFilial( 'NNR' ) + aLin[carPos('C7_LOCAL')], 'NNR_CODIGO' ) )
			oRet['__erro'] := 'Armazém '+ AllTrim( aLin[carPos('C7_LOCAL')] ) +' não cadastrado.'
			return oRet
		endif
	else
		nVal := ssNum( oPay['valor'] )
		if nVal < 0
			oRet['__erro'] := 'Informe um número válido (zero ou maior).'
			return oRet
		endif
		do case
		case cCampo == 'QUANT'
			aLin[carPos('QUANT')] := nVal
			aLin[carPos('TOTAL')] := nVal * aLin[carPos('PRECO')]
			if carPos( 'QTSEGUM' ) > 0
				aLin[carPos('QTSEGUM')] := ConvUM( aLin[carPos('C7_PRODUTO')], nVal, 0, 2 )
			endif
		case cCampo == 'PRECO'
			aLin[carPos('PRECO')] := nVal
			aLin[carPos('TOTAL')] := aLin[carPos('QUANT')] * nVal
			if carPos( 'VALSEGUM' ) > 0 .and. aLin[carPos('QTSEGUM')] > 0
				aLin[carPos('VALSEGUM')] := Round( aLin[carPos('TOTAL')] / aLin[carPos('QTSEGUM')], 2 )
			endif
		case cCampo == 'TOTAL'
			aLin[carPos('TOTAL')] := nVal
			if aLin[carPos('QUANT')] > 0
				aLin[carPos('PRECO')] := nVal / aLin[carPos('QUANT')]
			else
				aLin[carPos('PRECO')] := nVal
			endif
			if carPos( 'VALSEGUM' ) > 0 .and. aLin[carPos('QTSEGUM')] > 0
				aLin[carPos('VALSEGUM')] := Round( nVal / aLin[carPos('QTSEGUM')], 2 )
			endif
		case cCampo == 'C7_IPI'
			aLin[carPos('C7_IPI')] := nVal
			if ValType( oPay['ipiPadrao'] ) == 'L' .and. oPay['ipiPadrao']
				DBSelectArea( 'SB1' )
				SB1->( DBSetOrder( 1 ) )
				if SB1->( DBSeek( FWxFilial( 'SB1' ) + aLin[carPos('C7_PRODUTO')] ) )
					RecLock( 'SB1', .F. )
					SB1->B1_IPI := nVal
					SB1->( MsUnlock() )
				endif
			endif
		case cCampo == 'QTSEGUM'
			nQtd := ConvUM( aLin[carPos('C7_PRODUTO')], nVal, nVal, 1 )
			aLin[carPos('QTSEGUM')] := nVal
			aLin[carPos('QUANT')]   := nQtd
			aLin[carPos('TOTAL')]   := nQtd * aLin[carPos('PRECO')]
			if nVal > 0
				aLin[carPos('VALSEGUM')] := aLin[carPos('TOTAL')] / nVal
			endif
		case cCampo == 'VALSEGUM'
			aLin[carPos('VALSEGUM')] := nVal
			aLin[carPos('TOTAL')] := nVal * aLin[carPos('QTSEGUM')]
			if aLin[carPos('QUANT')] > 0
				aLin[carPos('PRECO')] := aLin[carPos('TOTAL')] / aLin[carPos('QUANT')]
			endif
		otherwise
			aLin[carPos(cCampo)] := nVal
		endcase
	endif

	oBrwCar:aCols[nLin] := aLin
	ssChgCar()

	oRet := ssResp( { cProd } )
	oRet['carrinho'] := ssCarJs()

return oRet

/*/{Protheus.doc} ssCarRep
Replica o conteúdo de uma coluna do item informado para todos os itens da filial no carrinho (mesma replicação do
Ctrl+R do carrinho clássico, com a confirmação feita na página)
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { key, fil, cod, campo }
@return object, oRet (JsonObject)
/*/
static function ssCarRep( oPay )

	local oRet     := JsonObject():New() as object
	local cCampo   := Upper( AllTrim( ssTxtIn( oPay['campo'] ) ) ) as character
	local lCentral := entCent() as logical
	local aCods    := {} as array
	local nLin     := 0 as numeric
	local nLinF    := 0 as numeric
	local nLinPro  := 0 as numeric
	local nProFil  := 0 as numeric
	local nQtdUM1  := 0 as numeric
	local nX       := 0 as numeric
	local xInfo

	if ! ssCarKey( oPay )
		oRet['__erro'] := 'Carrinho não encontrado.'
		return oRet
	endif
	nLin := ssCarLin( ssTxtIn( oPay['fil'] ), ssTxtIn( oPay['cod'] ) )
	if nLin == 0 .or. aScan( aAltCar, {|x| AllTrim( x ) == cCampo } ) == 0 .or. carPos( cCampo ) == 0
		oRet['__erro'] := 'Não é possível replicar esta coluna.'
		return oRet
	endif

	xInfo := oBrwCar:aCols[nLin][carPos(cCampo)]
	for nX := 1 to len( oBrwCar:aCols )
		oBrwCar:aCols[nX][carPos(cCampo)] := xInfo
		aAdd( aCods, oBrwCar:aCols[nX][carPos('C7_PRODUTO')] )
		nLinF := aScan( aCarFil, {|x| x[carPos('C7_PRODUTO')] == oBrwCar:aCols[nX][carPos('C7_PRODUTO')] .and.;
									  x[carPos('C7_FORNECE')] == oBrwCar:aCols[nX][carPos('C7_FORNECE')] .and.;
									  x[carPos('C7_LOJA')] == oBrwCar:aCols[nX][carPos('C7_LOJA')] .and. x[len(x)] == cCbo } )
		nLinPro := aScan( aColPro, {|x| x[nPosPrd] == oBrwCar:aCols[nX][carPos('C7_PRODUTO')] .and.;
										x[nPosFor] == oBrwCar:aCols[nX][carPos('C7_FORNECE')] .and. x[nPosLoj] == oBrwCar:aCols[nX][carPos('C7_LOJA')] } )
		nProFil := aScan( _aProdFil, {|x| x[nPosPrd] == oBrwCar:aCols[nX][carPos('C7_PRODUTO')] .and. x[len(x)] == cCbo } )
		if nLinF > 0
			if cCampo == 'QUANT'
				oBrwCar:aCols[nX][carPos('TOTAL')] := xInfo * oBrwCar:aCols[nX][carPos('PRECO')]
				if carPos( 'QTSEGUM' ) > 0
					oBrwCar:aCols[nX][carPos('QTSEGUM')] := ConvUM( oBrwCar:aCols[nX][carPos('C7_PRODUTO')], xInfo, 0, 2 )
				endif
				aCarFil[nLinF][carPos('QUANT')] := xInfo
				aCarFil[nLinF][carPos('TOTAL')] := oBrwCar:aCols[nX][carPos('TOTAL')]
				repQtd( oBrwCar:aCols[nX][carPos('C7_PRODUTO')], xInfo, nProFil, nLinPro, lCentral )
			elseif cCampo == 'PRECO'
				oBrwCar:aCols[nX][carPos('TOTAL')] := xInfo * oBrwCar:aCols[nX][carPos('QUANT')]
				aCarFil[nLinF][carPos('PRECO')] := xInfo
				aCarFil[nLinF][carPos('TOTAL')] := oBrwCar:aCols[nX][carPos('TOTAL')]
				repPrc( nProFil, nLinPro, xInfo )
			elseif cCampo == 'TOTAL'
				if oBrwCar:aCols[nX][carPos('QUANT')] > 0
					oBrwCar:aCols[nX][carPos('PRECO')] := xInfo / oBrwCar:aCols[nX][carPos('QUANT')]
				endif
				aCarFil[nLinF][carPos('TOTAL')] := xInfo
				aCarFil[nLinF][carPos('PRECO')] := oBrwCar:aCols[nX][carPos('PRECO')]
				repPrc( nProFil, nLinPro, oBrwCar:aCols[nX][carPos('PRECO')] )
			elseif cCampo == 'QTSEGUM'
				nQtdUM1 := ConvUM( oBrwCar:aCols[nX][carPos('C7_PRODUTO')], xInfo, xInfo, 1 )
				oBrwCar:aCols[nX][carPos('QUANT')] := nQtdUM1
				oBrwCar:aCols[nX][carPos('TOTAL')] := nQtdUM1 * oBrwCar:aCols[nX][carPos('PRECO')]
				aCarFil[nLinF][carPos('QTSEGUM')] := xInfo
				aCarFil[nLinF][carPos('QUANT')]   := nQtdUM1
				aCarFil[nLinF][carPos('TOTAL')]   := oBrwCar:aCols[nX][carPos('TOTAL')]
				repQtd( oBrwCar:aCols[nX][carPos('C7_PRODUTO')], nQtdUM1, nProFil, nLinPro, lCentral )
			else
				aCarFil[nLinF][carPos(cCampo)] := xInfo
			endif
		endif
	next nX
	ssChgCar()

	oRet := ssResp( aCods, 'Coluna replicada para todos os itens da filial.' )
	oRet['carrinho'] := ssCarJs()

return oRet

/*/{Protheus.doc} ssCarDel
Remove o item do carrinho da filial (mesmas regras de delItCar, com a confirmação feita na página): sem o produto
em outra filial do carrinho, ele é desmarcado na análise e sai do carrinho consolidado
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { key, fil, cod }
@return object, oRet (JsonObject)
/*/
static function ssCarDel( oPay )

	local oRet  := JsonObject():New() as object
	local cProd := "" as character
	local nPos  := 0 as numeric
	local nLin  := 0 as numeric

	if ! ssCarKey( oPay )
		oRet['__erro'] := 'Carrinho não encontrado.'
		return oRet
	endif
	nLin := ssCarLin( ssTxtIn( oPay['fil'] ), ssTxtIn( oPay['cod'] ) )
	if nLin == 0
		oRet['__erro'] := 'Item não encontrado no carrinho desta filial.'
		return oRet
	endif
	cProd := oBrwCar:aCols[nLin][carPos('C7_PRODUTO')]

	nPos := aScan( aCarFil, {|x| x[carPos('C7_PRODUTO')] == cProd .and. x[carPos('C7_FORNECE')] == cGetFor .and.;
								  x[carPos('C7_LOJA')] == cGetLoj .and. x[len(x)] == cCbo } )
	if nPos > 0
		aDel( aCarFil, nPos )
		aSize( aCarFil, len( aCarFil ) - 1 )
	endif
	if aScan( aCarFil, {|x| x[carPos('C7_PRODUTO')] == cProd .and. x[carPos('C7_FORNECE')] == cGetFor .and. x[carPos('C7_LOJA')] == cGetLoj } ) == 0
		nPos := aScan( aCarCom, {|x| x[carPos('C7_PRODUTO')] == cProd } )
		if nPos > 0
			aDel( aCarCom, nPos )
			aSize( aCarCom, len( aCarCom ) - 1 )
		endif
		checkForn( cGetFor, cGetLoj )
		nPos := aScan( aColPro, {|x| x[nPosPrd] == cProd } )
		if nPos > 0
			aColPro[nPos][nPosChk] := .F.
			ssSync( nPos )
		endif
	endif
	saveData( 'carrinho', aCarCom, aHeaCar, .F. )
	saveData( 'carrinho_filial', aCarFil, aHeaCar )

	oRet := ssResp( { cProd }, 'Item removido do carrinho.' )
	cSSCarK := ""
	if ssCarPrep( cGetFor, cGetLoj )
		oRet['carrinho'] := ssCarJs()
	endif

return oRet

/*/{Protheus.doc} ssCarCab
Cabeçalho do carrinho alterado na página (emissão, condição de pagamento, contato, e-mail, frete, transportadora,
desconto e comprador), com as mesmas validações dos campos do carrinho clássico
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { key, cab: {...}, base: 'valor' | 'perc' }
@return object, oRet (JsonObject)
/*/
static function ssCarCab( oPay )

	local oRet   := JsonObject():New() as object
	local oCab   as object
	local cCond  := "" as character
	local cFrete := "" as character
	local cTrp   := "" as character
	local cTrpLj := "" as character
	local cComp  := "" as character
	local cMail  := "" as character
	local dEmis  as date
	local cErro  := "" as character

	if ! ssCarKey( oPay )
		oRet['__erro'] := 'Carrinho não encontrado.'
		return oRet
	endif
	oCab := oPay['cab']
	if ValType( oCab ) != 'J'
		oCab := JsonObject():New()
	endif

	if oCab:hasProperty( 'emissao' )
		dEmis := StoD( StrTran( ssTxtIn( oCab['emissao'] ), '-', '' ) )
		if Empty( dEmis )
			cErro := 'Informe a data de emissão.'
		else
			dGetEmi := dEmis
		endif
	endif
	if Empty( cErro ) .and. oCab:hasProperty( 'cond' )
		cCond := PadR( Upper( ssTxtIn( oCab['cond'] ) ), TAMSX3( 'C7_COND' )[1] )
		if Empty( RetField( 'SE4', 1, FWxFilial( 'SE4' ) + cCond, 'E4_CODIGO' ) )
			cErro := 'Condição de pagamento '+ AllTrim( cCond ) +' não cadastrada.'
		else
			cGetCon := cCond
			cGetDes := RetField( 'SE4', 1, FWxFilial( 'SE4' ) + cGetCon, 'E4_DESCRI' )
		endif
	endif
	if Empty( cErro ) .and. oCab:hasProperty( 'email' )
		cMail := AllTrim( ssTxtIn( oCab['email'] ) )
		if ! Empty( cMail ) .and. ( At( '@', cMail ) == 0 .or. At( '.', SubStr( cMail, At( '@', cMail ) ) ) == 0 )
			cErro := 'E-mail do fornecedor inválido.'
		else
			cGetMai := PadR( cMail, TAMSX3( 'A2_EMAIL' )[1] )
		endif
	endif
	if Empty( cErro ) .and. oCab:hasProperty( 'contato' )
		cContat := PadR( ssTxtIn( oCab['contato'] ), TAMSX3( 'C7_CONTATO' )[1] )
	endif
	if Empty( cErro ) .and. oCab:hasProperty( 'comprador' )
		cComp := PadR( Upper( ssTxtIn( oCab['comprador'] ) ), TAMSX3( 'Y1_COD' )[1] )
		if ! Empty( cComp ) .and. Empty( RetField( 'SY1', 1, FWxFilial( 'SY1' ) + cComp, 'Y1_COD' ) )
			cErro := 'Comprador '+ AllTrim( cComp ) +' não cadastrado.'
		else
			cGetCom := cComp
		endif
	endif
	if Empty( cErro ) .and. oCab:hasProperty( 'frete' )
		cFrete := Left( Upper( ssTxtIn( oCab['frete'] ) ), 1 )
		if cFrete $ 'C|F|S' .and. cFrete != cCboFrt
			// Troca do tipo de frete: limpa transportadora e frete (fChgObjFr)
			cCboFrt := cFrete
			cTransp := ""
			cTransLj := ""
			nGetFre := 0
			nPerFre := 0
		endif
	endif
	if Empty( cErro ) .and. cCboFrt $ 'C|F'
		if oCab:hasProperty( 'percFrete' ) .and. ValType( oPay['base'] ) == 'C' .and. oPay['base'] == 'perc'
			nPerFre := Max( ssNum( oCab['percFrete'] ), 0 )
			lPrice  := .F.
		elseif oCab:hasProperty( 'valFrete' )
			nGetFre := Max( ssNum( oCab['valFrete'] ), 0 )
			lPrice  := .T.
		endif
		if oCab:hasProperty( 'transp' )
			cTrp   := Upper( AllTrim( ssTxtIn( oCab['transp'] ) ) )
			cTrpLj := Upper( AllTrim( ssTxtIn( oCab['transLj'] ) ) )
			if ! Empty( cTrp )
				if cCboFrt == 'C' .and. Empty( RetField( 'SA4', 1, FWxFilial( 'SA4' ) + cTrp, 'A4_COD' ) )
					cErro := 'Transportadora '+ cTrp +' não cadastrada.'
				elseif cCboFrt == 'F' .and. Empty( RetField( 'SA2', 1, FWxFilial( 'SA2' ) + PadR( cTrp, TAMSX3('A2_COD')[1] ) + cTrpLj, 'A2_COD' ) )
					cErro := 'Fornecedor transportador '+ cTrp +'/'+ cTrpLj +' não cadastrado.'
				endif
			endif
			if Empty( cErro )
				if cCboFrt == 'F'
					cTransp  := PadR( cTrp, TAMSX3( 'A2_COD' )[1] )
					cTransLj := PadR( cTrpLj, TAMSX3( 'A2_LOJA' )[1] )
				else
					cTransp  := PadR( cTrp, TAMSX3( 'A4_COD' )[1] )
					cTransLj := ""
				endif
			endif
		endif
	elseif cCboFrt == 'S'
		nGetFre := 0
		nPerFre := 0
	endif
	if Empty( cErro ) .and. oCab:hasProperty( 'desconto' )
		nDescont := Max( ssNum( oCab['desconto'] ), 0 )
	endif

	ssCarSel( cCbo )
	if ! Empty( cErro )
		oRet['__erro'] := cErro
	endif
	oRet['carrinho'] := ssCarJs()

return oRet

/*/{Protheus.doc} ssCarVal
Validações do carrinho antes da geração (as mesmas de fValPed, em todas as filiais do carrinho)
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@return array, aErros - mensagens (vazio quando o carrinho está pronto)
/*/
static function ssCarVal()

	local aErros  := {} as array
	local cFilAtu := cCbo as character
	local nTam    := 0 as numeric
	local nX      := 0 as numeric
	local nY      := 0 as numeric

	if _cPedSol == '1'
		if Empty( cGetCon )
			aAdd( aErros, 'Informe a condição de pagamento.' )
		endif
		if Empty( cGetFor ) .or. Empty( cGetLoj )
			aAdd( aErros, 'Informe o fornecedor.' )
		endif
	endif
	for nX := 1 to len( aSSCbo )
		ssCarSel( SubStr( aSSCbo[nX], 1, len( cFilAnt ) ) )
		nTam := len( oBrwCar:aHeader ) + 1
		if len( oBrwCar:aCols ) == 0
			aAdd( aErros, 'Filial '+ AllTrim( cCbo ) +': carrinho sem itens.' )
		endif
		for nY := 1 to len( oBrwCar:aCols )
			if ! oBrwCar:aCols[nY][nTam] .and. ( oBrwCar:aCols[nY][carPos('QUANT')] == 0 .or. oBrwCar:aCols[nY][carPos('PRECO')] == 0 .or. oBrwCar:aCols[nY][carPos('TOTAL')] == 0 )
				aAdd( aErros, 'Filial '+ AllTrim( cCbo ) +': '+ AllTrim( oBrwCar:aCols[nY][carPos('C7_DESCRI')] ) +' com quantidade, preço ou total zerado.' )
			endif
		next nY
	next nX
	ssCarSel( cFilAtu )

return aErros

/*/{Protheus.doc} ssCarGera
Gera o pedido (ou a solicitação) de compra de cada filial do carrinho pela mesma rotina da interface clássica
(fGrvPed). As confirmações são respondidas na página: entrega centralizada com cálculo individual e workflow da
solicitação ao comprador; impressão e e-mail do pedido ficam disponíveis na página depois da geração
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { key, entCenOk, wf }
@return object, oRet (JsonObject)
/*/
static function ssCarGera( oPay )

	local oRet   := JsonObject():New() as object
	local oDoc   as object
	local aDocs  := {} as array
	local aErros := {} as array
	local lOk    := .F. as logical
	local nX     := 0 as numeric

	if ! ssCarKey( oPay )
		oRet['__erro'] := 'Carrinho não encontrado.'
		return oRet
	endif

	aErros := ssCarVal()
	if len( aErros ) > 0
		oRet['__erro'] := 'Revise o carrinho antes de gerar.'
		oRet['erros']  := aErros
		return oRet
	endif

	// Entrega centralizada com cálculo individual por filial: confirmação na página (avEntCen)
	if entCent() .and. ! aConfig[33] == '2' .and. ! ( ValType( oPay['entCenOk'] ) == 'L' .and. oPay['entCenOk'] )
		oRet['confirmar'] := 'A compra multi-filial está com a entrega centralizada na filial '+ AllTrim( cFilAnt ) +;
							 ', mas o modo de cálculo multi-filial está como Individual por Filial. O documento é gerado inteiro para a filial '+;
							 AllTrim( cFilAnt ) +' e, ao recarregar a análise, as demais filiais voltam a sugerir a compra da demanda já atendida, '+;
							 'com risco de compra em dobro. Deseja gerar mesmo assim?'
		return oRet
	endif
	_lWebOk := .T.
	_lWebWf := ValType( oPay['wf'] ) == 'L' .and. oPay['wf']
	aSSDocs := {}

	// Posiciona o fornecedor na tabela de carrinhos (fGrvPed elimina o registro posicionado ao concluir)
	FORTMP->( DBSetOrder( 2 ) )
	FORTMP->( DBSeek( cGetFor + cGetLoj ) )

	Processa( {|| lOk := fGrvPed( oSSCbo, aSSCbo, cCbo, cGetFor, cGetLoj ) }, 'Aguarde!',;
			  'Incluindo '+ ssDocNome() +' de compra...' )

	for nX := 1 to len( aSSDocs )
		oDoc := JsonObject():New()
		oDoc['tipo']  := aSSDocs[nX][1]
		oDoc['fil']   := AllTrim( aSSDocs[nX][2] )
		oDoc['num']   := AllTrim( aSSDocs[nX][3] )
		oDoc['forn']  := cGetFor
		oDoc['loja']  := cGetLoj
		oDoc['nome']  := AllTrim( RetField( 'SA2', 1, FWxFilial( 'SA2' ) + cGetFor + cGetLoj, 'A2_NREDUZ' ) )
		oDoc['total'] := aSSDocs[nX][4]
		oDoc['itens'] := aSSDocs[nX][5]
		oDoc['hora']  := Left( Time(), 5 )
		aAdd( aDocs, oDoc )
	next nX

	cSSCarK := ""
	oRet := ssResp( {} )
	oRet['ok']   := lOk
	oRet['docs'] := aDocs
	oRet['envMail'] := AllTrim( SuperGetMv( "MV_ENVPED",, '0' ) ) $ '1|2'
	if ! lOk .and. len( aDocs ) == 0
		oRet['__erro'] := 'O documento não foi gerado. Confira a mensagem de erro exibida pela rotina padrão.'
	endif

return oRet

/*/{Protheus.doc} ssDocNome
Nome do documento gerado no fechamento do carrinho (pedido ou solicitação), para as mensagens
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@return character, cDoc
/*/
static function ssDocNome()

	local cDoc := "pedido" as character

	if _cPedSol == '2'
		cDoc := "solicitação"
	endif

return cDoc

/*/{Protheus.doc} ssCarVaz
Esvazia todos os carrinhos e a lista de produção (desmarca todos os produtos marcados na análise)
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@return object, oRet (JsonObject)
/*/
static function ssCarVaz()

	local nX := 0 as numeric

	for nX := 1 to len( aColPro )
		if aColPro[nX][nPosChk]
			oBrwPro:GoTo( nX )
			fMarkPro()
			ssSync( nX )
		endif
	next nX
	cSSCarK := ""

return ssResp( {}, 'Carrinhos esvaziados.' )

/*/{Protheus.doc} ssPedImp
Impressão do pedido de compra gerado (mesmo relatório da interface clássica)
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { fil, num }
@return object, oRet (JsonObject)
/*/
static function ssPedImp( oPay )

	local oRet := JsonObject():New() as object

	GMPCPrint( PadR( ssTxtIn( oPay['fil'] ), len( cFilAnt ) ), PadR( ssTxtIn( oPay['num'] ), TAMSX3('C7_NUM')[1] ) )
	oRet['ok'] := .T.

return oRet

/*/{Protheus.doc} ssPedMail
Envio do pedido de compra por e-mail ao fornecedor (mesmo envio da interface clássica, rotina padrão A120Mail)
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { fil, num }
@return object, oRet (JsonObject)
/*/
static function ssPedMail( oPay )

	local oRet    := JsonObject():New() as object
	local cFilBkp := cFilAnt as character

	cFilAnt := PadR( ssTxtIn( oPay['fil'] ), len( cFilAnt ) )
	FWSM0Util():setSM0PositionBycFilAnt()
	Processa( {|| sndMail( PadR( ssTxtIn( oPay['num'] ), TAMSX3('C7_NUM')[1] ) ) }, 'Aguarde', 'Preparando envio de e-mail para o fornecedor...' )
	cFilAnt := cFilBkp
	FWSM0Util():setSM0PositionBycFilAnt()
	oRet['ok'] := .T.

return oRet

/*/{Protheus.doc} ssProdArg
Produto da análise informado pela página (código do servidor, para uso seguro nas consultas)
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { cod }
@return character, cProd - vazio quando o produto não está na análise
/*/
static function ssProdArg( oPay )

	local cProd := "" as character
	local nLin  := ssPosic( ssTxtIn( oPay['cod'] ) ) as numeric

	if nLin > 0
		cProd := aColPro[nLin][nPosPrd]
	endif

return cProd

/*/{Protheus.doc} ssPedidos
Pedidos de compra em aberto das filiais analisadas, do produto ou de todos (com busca por fornecedor e produto),
pela mesma consulta da tela de pedidos em aberto da interface clássica
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { cod, tudo, forn, prod }
@return object, oRet (JsonObject)
/*/
static function ssPedidos( oPay )

	local oRet  := JsonObject():New() as object
	local oLin  as object
	local aLista := {} as array
	local cProd := "" as character
	local lTudo := ValType( oPay['tudo'] ) == 'L' .and. oPay['tudo'] as logical
	local nX    := 0 as numeric

	Private aColsEx := {} as array

	if ! lTudo
		cProd := ssProdArg( oPay )
	endif
	if lTudo .or. ! Empty( cProd )
		fPedPen( .T., 2, cProd, lTudo, ssSqlTxt( ssTxtIn( oPay['forn'] ) ), ssSqlTxt( ssTxtIn( oPay['prod'] ) ) )
		for nX := 1 to Min( len( aColsEx ), 2000 )
			oLin := JsonObject():New()
			oLin['bloq']    := aColsEx[nX][1] == 'BR_AZUL'
			oLin['fil']     := AllTrim( aColsEx[nX][2] )
			oLin['filEnt']  := AllTrim( aColsEx[nX][3] )
			oLin['num']     := AllTrim( aColsEx[nX][4] )
			oLin['item']    := AllTrim( aColsEx[nX][5] )
			oLin['cod']     := AllTrim( aColsEx[nX][6] )
			oLin['desc']    := AllTrim( aColsEx[nX][7] )
			oLin['qtd']     := aColsEx[nX][8]
			oLin['saldo']   := aColsEx[nX][9]
			oLin['preco']   := aColsEx[nX][10]
			oLin['total']   := aColsEx[nX][11]
			oLin['emissao'] := ssDt( aColsEx[nX][12] )
			oLin['entrega'] := ssDt( aColsEx[nX][13] )
			oLin['forn']    := aColsEx[nX][14]
			oLin['loja']    := aColsEx[nX][15]
			oLin['fornNome'] := AllTrim( aColsEx[nX][16] )
			oLin['usuario'] := AllTrim( aColsEx[nX][17] )
			aAdd( aLista, oLin )
		next nX
	endif
	oRet['lista'] := aLista
	oRet['hoje']  := ssDt( Date() )

return oRet

/*/{Protheus.doc} ssSolic
Solicitações de compra em aberto do produto nas filiais analisadas (mesma consulta da interface clássica)
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { cod }
@return object, oRet (JsonObject)
/*/
static function ssSolic( oPay )

	local oRet   := JsonObject():New() as object
	local oLin   as object
	local aLista := {} as array
	local aSol   := {} as array
	local cProd  := ssProdArg( oPay ) as character
	local nX     := 0 as numeric

	if ! Empty( cProd )
		aSol := getSolic( cProd )
		for nX := 1 to len( aSol )
			oLin := JsonObject():New()
			oLin['parcial']     := aSol[nX][1] == 'BR_AZUL'
			oLin['fil']         := AllTrim( aSol[nX][2] )
			oLin['filEnt']      := AllTrim( aSol[nX][3] )
			oLin['num']         := AllTrim( aSol[nX][4] )
			oLin['item']        := AllTrim( aSol[nX][5] )
			oLin['qtd']         := aSol[nX][6]
			oLin['saldo']       := aSol[nX][7]
			oLin['preco']       := aSol[nX][8]
			oLin['emissao']     := ssDt( aSol[nX][9] )
			oLin['necessidade'] := ssDt( aSol[nX][10] )
			oLin['solicitante'] := AllTrim( aSol[nX][11] )
			aAdd( aLista, oLin )
		next nX
	endif
	oRet['lista'] := aLista

return oRet

/*/{Protheus.doc} ssOps
Ordens de produção em aberto do produto nas filiais analisadas
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { cod }
@return object, oRet (JsonObject)
/*/
static function ssOps( oPay )

	local oRet   := JsonObject():New() as object
	local oLin   as object
	local aLista := {} as array
	local cProd  := ssProdArg( oPay ) as character
	local cQuery := "" as character
	local cAlias := "" as character

	if ! Empty( cProd )
		cQuery := "SELECT C2.C2_FILIAL, C2.C2_NUM, C2.C2_ITEM, C2.C2_SEQUEN, C2.C2_EMISSAO, C2.C2_DATPRF, C2.C2_QUANT, C2.C2_QUJE "
		cQuery += "FROM "+ RetSqlName( 'SC2' ) +" C2 "
		cQuery += "WHERE C2.C2_FILIAL "+ U_JSFILIAL( 'SC2', _aFil ) +" "
		cQuery += "  AND C2.C2_PRODUTO = '"+ cProd +"' "
		cQuery += "  AND C2.C2_DATRF   = '"+ Space( TAMSX3( 'C2_DATRF' )[1] ) +"' "
		cQuery += "  AND C2.C2_QUANT   > C2.C2_QUJE "
		cQuery += "  AND C2.D_E_L_E_T_ = ' ' "
		cQuery += "ORDER BY C2.C2_FILIAL, C2.C2_DATPRF, C2.C2_NUM "
		cAlias := MPSysOpenQuery( ChangeQuery( cQuery ) )
		while ! ( cAlias )->( EOF() )
			oLin := JsonObject():New()
			oLin['fil']     := AllTrim( ( cAlias )->C2_FILIAL )
			oLin['num']     := AllTrim( ( cAlias )->C2_NUM + ( cAlias )->C2_ITEM + ( cAlias )->C2_SEQUEN )
			oLin['emissao'] := ssDt( StoD( ( cAlias )->C2_EMISSAO ) )
			oLin['entrega'] := ssDt( StoD( ( cAlias )->C2_DATPRF ) )
			oLin['qtd']     := ( cAlias )->C2_QUANT
			oLin['quje']    := ( cAlias )->C2_QUJE
			aAdd( aLista, oLin )
			( cAlias )->( DBSkip() )
		end
		( cAlias )->( DBCloseArea() )
	endif
	oRet['lista'] := aLista

return oRet

/*/{Protheus.doc} ssEmpen
Empenhos do produto (pedidos de venda liberados e ordens de produção), pela mesma consulta da tela de empenhos da
interface clássica, inclusive com controle de endereço
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { cod }
@return object, oRet (JsonObject)
/*/
static function ssEmpen( oPay )

	local oRet   := JsonObject():New() as object
	local oLin   as object
	local aLista := {} as array
	local cProd  := ssProdArg( oPay ) as character
	local cAlias := "" as character
	local lEnder := .F. as logical

	if ! Empty( cProd )
		lEnder := AllTrim( RetField( 'SB1', 1, FWxFilial( 'SB1' ) + cProd, 'B1_LOCALIZ' ) ) == 'S' .and. AllTrim( SuperGetMv( 'MV_LOCALIZ',, 'N' ) ) == 'S'
		cAlias := MPSysOpenQuery( getQrEmp( cProd, lEnder ) )
		while ! ( cAlias )->( EOF() )
			oLin := JsonObject():New()
			oLin['num']      := AllTrim( ( cAlias )->NUMERO )
			oLin['item']     := AllTrim( ( cAlias )->ITEM )
			oLin['qtd']      := ( cAlias )->QUANT
			oLin['tipo']     := ( cAlias )->TIPO
			oLin['local']    := AllTrim( ( cAlias )->ARMAZEM )
			oLin['endereco'] := AllTrim( ( cAlias )->ENDERECO )
			oLin['data']     := ssDt( StoD( ( cAlias )->DATAEMP ) )
			oLin['prodPai']  := AllTrim( ( cAlias )->PRODPAI )
			oLin['descPai']  := AllTrim( ( cAlias )->DESCRICAO )
			aAdd( aLista, oLin )
			( cAlias )->( DBSkip() )
		end
		( cAlias )->( DBCloseArea() )
	endif
	oRet['lista']  := aLista
	oRet['emsatu'] := aConfig[24] == 'S'

return oRet

/*/{Protheus.doc} ssEntrad
Últimas entradas de compra do produto nas filiais analisadas (notas fiscais de entrada normais)
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { cod }
@return object, oRet (JsonObject)
/*/
static function ssEntrad( oPay )

	local oRet   := JsonObject():New() as object
	local oLin   as object
	local aLista := {} as array
	local cProd  := ssProdArg( oPay ) as character
	local cQuery := "" as character
	local cAlias := "" as character
	local nQtd   := 0 as numeric

	if ! Empty( cProd )
		cQuery := "SELECT D1.D1_FILIAL, D1.D1_DOC, D1.D1_SERIE, D1.D1_FORNECE, D1.D1_LOJA, A2.A2_NREDUZ, D1.D1_DTDIGIT, "
		cQuery += "       D1.D1_QUANT, D1.D1_VUNIT, D1.D1_TOTAL "
		cQuery += "FROM "+ RetSqlName( 'SD1' ) +" D1 "
		cQuery += "INNER JOIN "+ RetSqlName( 'SA2' ) +" A2 "
		cQuery += " ON A2.A2_FILIAL  = '"+ FWxFilial( 'SA2' ) +"' "
		cQuery += "AND A2.A2_COD     = D1.D1_FORNECE "
		cQuery += "AND A2.A2_LOJA    = D1.D1_LOJA "
		cQuery += "AND A2.D_E_L_E_T_ = ' ' "
		cQuery += "WHERE D1.D1_FILIAL "+ U_JSFILIAL( 'SD1', _aFil ) +" "
		cQuery += "  AND D1.D1_COD     = '"+ cProd +"' "
		cQuery += "  AND D1.D1_TIPO    = 'N' "
		cQuery += "  AND D1.D_E_L_E_T_ = ' ' "
		cQuery += "ORDER BY D1.D1_DTDIGIT DESC, D1.D1_DOC DESC "
		cAlias := MPSysOpenQuery( ChangeQuery( cQuery ) )
		while ! ( cAlias )->( EOF() ) .and. nQtd < 40
			oLin := JsonObject():New()
			oLin['fil']   := AllTrim( ( cAlias )->D1_FILIAL )
			oLin['nf']    := AllTrim( ( cAlias )->D1_DOC )
			oLin['serie'] := AllTrim( ( cAlias )->D1_SERIE )
			oLin['forn']  := ( cAlias )->D1_FORNECE
			oLin['loja']  := ( cAlias )->D1_LOJA
			oLin['fornNome'] := AllTrim( ( cAlias )->A2_NREDUZ )
			oLin['data']  := ssDt( StoD( ( cAlias )->D1_DTDIGIT ) )
			oLin['qtd']   := ( cAlias )->D1_QUANT
			oLin['custo'] := ( cAlias )->D1_VUNIT
			oLin['total'] := ( cAlias )->D1_TOTAL
			aAdd( aLista, oLin )
			nQtd++
			( cAlias )->( DBSkip() )
		end
		( cAlias )->( DBCloseArea() )
	endif
	oRet['lista'] := aLista

return oRet

/*/{Protheus.doc} ssSaidas
Saídas do produto (vendas e produção) no período de análise das configurações, pela mesma consulta da tela de
saídas da interface clássica (U_JSQRYSAI)
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { cod }
@return object, oRet (JsonObject)
/*/
static function ssSaidas( oPay )

	local oRet    := JsonObject():New() as object
	local oLin    as object
	local aLista  := {} as array
	local cProd   := ssProdArg( oPay ) as character
	local cQuery  := "" as character
	local cAlias  := "" as character
	local dDe     := StoD( "" ) as date
	local dAte    := CtoD( SubStr( AllTrim( SuperGetMv( 'MV_X_PNC12',, "" ) ), 1, 10 ) ) as date
	local nDUteis := 0 as numeric
	local nAux    := 0 as numeric
	local nQtd    := 0 as numeric

	if Empty( dAte )
		dAte := Date()
	endif
	if aConfig[15] == 'C'
		dDe := dAte - aConfig[14]
	else
		while nDUteis < aConfig[14]
			nDUteis := DateWorkDay( dAte - nAux, dAte, .T., .F., .F. )
			nAux++
		enddo
		dDe := dAte - nAux
	endif

	if ! Empty( cProd )
		cQuery := "SELECT TEMP.* FROM ( "+ U_JSQRYSAI( cProd, dDe, dAte, _aFil )
		if AllTrim( TCGetDB() ) $ "ORACLE|SQLSERVER"
			cQuery += ") TEMP "
		else
			cQuery += ") AS TEMP "
		endif
		cQuery += "ORDER BY TEMP.D2_EMISSAO DESC, TEMP.D2_DOC "
		cAlias := MPSysOpenQuery( cQuery )
		while ! ( cAlias )->( EOF() ) .and. nQtd < 500
			oLin := JsonObject():New()
			oLin['tipo']    := ( cAlias )->TIPO
			oLin['fil']     := AllTrim( ( cAlias )->D2_FILIAL )
			oLin['doc']     := AllTrim( ( cAlias )->D2_DOC ) +'/'+ AllTrim( ( cAlias )->D2_SERIE )
			oLin['data']    := ssDt( StoD( ( cAlias )->D2_EMISSAO ) )
			oLin['cliente'] := AllTrim( ( cAlias )->A1_NOME )
			oLin['local']   := AllTrim( ( cAlias )->D2_LOCAL )
			oLin['qtd']     := ( cAlias )->D2_QUANT
			aAdd( aLista, oLin )
			nQtd++
			( cAlias )->( DBSkip() )
		end
		( cAlias )->( DBCloseArea() )
	endif
	oRet['lista'] := aLista
	oRet['de']    := ssDt( dDe )
	oRet['ate']   := ssDt( dAte )

return oRet

/*/{Protheus.doc} ssNativo
Abre, a partir da nova interface, as telas que continuam na interface padrão do Protheus (cadastros e rotinas
padrão ou de configuração): perfis de cálculo, parâmetros internos, layout do pedido, notificações, assistente,
produção, rótulos, manutenção do produto, MRP, kardex, sequência de cálculo, documentos de entrada e formação de
preço, saídas, empenhos, pedidos, solicitações, OPs, alertas, importações e exportação. Depois do fechamento,
devolve à página os dados atualizados
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { rotina, cod }
@return object, oRet (JsonObject)
/*/
static function ssNativo( oPay )

	local oRet    as object
	local cRotina := AllTrim( ssTxtIn( oPay['rotina'] ) ) as character
	local cProd   := ssProdArg( oPay ) as character
	local cFilBkp := cFilAnt as character
	local cFilVin := "" as character
	local nLin    := 0 as numeric

	if cRotina $ 'rotulos|manut|mrp|kardex|sequencia|entradas|saidas|empenhos' .and. Empty( cProd )
		oRet := JsonObject():New()
		oRet['__erro'] := 'Selecione um produto da análise.'
		return oRet
	endif

	do case
	case cRotina == 'perfis'
		if U_JSPERFIL( cPerfil )
			hFormula := Nil
			if Empty( U_JSPFLFRM( cPerfil ) )
				cPerfil := U_JSPFLDEF()
			endif
			pflTroca()
		endif
		oRet := ssCarga( .F. )
		oRet['perfis'] := ssPerfis()
	case cRotina == 'parametros'
		fManPar()
		aConfig := U_JSGETCFG( .F. )
		oRet := JsonObject():New()
		oRet['ctx'] := ssIniCtx()
	case cRotina == 'layout'
		U_JSCFPDCO()
		oRet := JsonObject():New()
	case cRotina == 'notif'
		U_JSNOTIFY()
		oRet := JsonObject():New()
	case cRotina == 'cadNotif'
		U_JSNOTREG()
		oRet := JsonObject():New()
	case cRotina == 'assistente'
		U_JSGLBPAR( .F. )
		aConfig := U_JSGETCFG( .F. )
		oRet := JsonObject():New()
		oRet['ctx'] := ssIniCtx()
	case cRotina == 'producao'
		if U_JSORDPRD()
			oRet := ssCarga( .T. )
		else
			oRet := ssCarga( .F. )
		endif
	case cRotina == 'rotulos'
		nLin := ssPosic( cProd )
		if len( _aFil ) == 1
			cFilAnt := _aFil[1]
		endif
		cFilVin := FWxFilial( 'SB1' )
		cFilAnt := cFilBkp
		U_JSROTULO( aColPro[nLin][nPosPrd], aColPro[nLin][nPosDes], cFilVin )
		rotLoad()
		ssRotIds()
		oRet := ssResp( {} )
		oRet['rotulos'] := ssRotLis()
	case cRotina == 'manut'
		manutProd( cProd )
		oRet := ssCarga( .F. )
	case cRotina == 'mrp'
		mrpRemove( cProd )
		oRet := ssCarga( .F. )
	case cRotina == 'kardex'
		viewKardex( cProd )
		oRet := JsonObject():New()
	case cRotina == 'sequencia'
		U_JSSEQCAL( cProd )
		oRet := JsonObject():New()
	case cRotina == 'entradas'
		entryDocs( cProd )
		priceCheck( cProd )
		oRet := ssResp( { cProd } )
	case cRotina == 'saidas'
		outPuts( cProd )
		oRet := JsonObject():New()
	case cRotina == 'empenhos'
		fShowEm( cProd )
		oRet := JsonObject():New()
	case cRotina == 'pedidos'
		fPedFor()
		oRet := ssCarga( .F. )
	case cRotina == 'solic'
		fSolPend()
		oRet := ssCarga( .F. )
	case cRotina == 'ops'
		U_JSSHOWOP()
		oRet := ssCarga( .F. )
	case cRotina == 'eventos'
		fShowEv()
		oRet := ssCarga( .F. )
	case cRotina == 'impVinc'
		impPrdFor()
		oRet := JsonObject():New()
	case cRotina == 'impInd'
		cLastRun := AllTrim( impData( cLastRun ) )
		oRet := JsonObject():New()
	case cRotina == 'exportar'
		printBrw( oBrwPro )
		oRet := JsonObject():New()
	otherwise
		oRet := JsonObject():New()
		oRet['__erro'] := 'Rotina não disponível: '+ cRotina
	endcase

return oRet

/*/{Protheus.doc} ssPerfis
Perfis de cálculo ativos para o combo da página
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@return array, aLista - { id, desc }
/*/
static function ssPerfis()

	local aLista  := {} as array
	local aPerfis := U_JSPFLCBO( cPerfil ) as array
	local oPfl    as object
	local nX      := 0 as numeric

	for nX := 1 to len( aPerfis )
		oPfl := JsonObject():New()
		oPfl['id']   := SubStr( aPerfis[nX], 1, At( '=', aPerfis[nX] ) - 1 )
		oPfl['desc'] := SubStr( aPerfis[nX], At( '=', aPerfis[nX] ) + 1 )
		aAdd( aLista, oPfl )
	next nX

return aLista

/*/{Protheus.doc} ssRotLis
Rótulos cadastrados para a página
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@return array, aLista - { id, nome, cor }
/*/
static function ssRotLis()

	local aLista  := {} as array
	local aRotLis := U_JSROTLIS() as array
	local oRot    as object
	local nX      := 0 as numeric

	for nX := 1 to len( aRotLis )
		oRot := JsonObject():New()
		oRot['id']   := aRotLis[nX][1]
		oRot['nome'] := aRotLis[nX][2]
		oRot['cor']  := aRotLis[nX][3]
		aAdd( aLista, oRot )
	next nX

return aLista

/*/{Protheus.doc} ssSalvar
"Continuar mais tarde": grava filtros, filiais e carrinhos no processo salvo para a próxima abertura
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@return object, oRet (JsonObject)
/*/
static function ssSalvar()

	local oRet := JsonObject():New() as object

	if ! aConfig[29] == 'S'
		oRet['__erro'] := 'O salvamento do processo de compra está desabilitado nos parâmetros internos.'
	else
		saveData( 'filters', _aFilters, , .F. )
		saveData( 'filtro_ia', , , .F. )
		saveData( 'rotulos', , , .F. )
		saveData( 'carrinho', aCarCom, aHeaCar, .F. )
		saveData( 'carrinho_filial', aCarFil, aHeaCar )
		oRet['msg'] := 'Processo salvo. Na próxima abertura o SmartSupply oferece continuar de onde parou.'
	endif

return oRet

/*/{Protheus.doc} ssSair
Fechamento da nova interface com as mesmas opções da interface clássica quando há carrinhos: descartar o carrinho
ou continuar mais tarde (a escolha é feita na página)
@type function
@version 28.0001
@author Jean Carlos Pandolfo Saggin
@since 24/11/2026
@param oPay, object, { modo: 'descartar' | 'continuar' }
@return object, oRet (JsonObject)
/*/
static function ssSair( oPay )

	local oRet  := JsonObject():New() as object
	local cModo := AllTrim( ssTxtIn( oPay['modo'] ) ) as character

	if cModo == 'descartar'
		fErase( U_JSPATHSV() )
		if ValType( oRestore ) == 'J'
			FreeObj( oRestore )
		endif
		oRestore := Nil
	elseif cModo == 'continuar'
		ssSalvar()
	endif
	oRet['ok'] := .T.
	ssFecha()

return oRet
