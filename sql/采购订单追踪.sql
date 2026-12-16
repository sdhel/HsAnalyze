SET QUOTED_IDENTIFIER ON;

SET ANSI_NULLS ON;


GO
ALTER PROCEDURE [dbo].[spmmPurchaseContractQuery]
@iContractType INT, -- 合同类型(0为坯布采购合同,1为成品采购合同,2为原纱采购合同信息,3为色纱采购合同信息，其他为不指定合同类型)
@sCondition NVARCHAR (3000), -- 查询条件
@bIsDisplayPriceInfo BIT=1, -- 是否显示单价信息
@iTopCount INT=0, -- TOP 数
@sOrderByFields NVARCHAR (100)=N'' -- 排序字段
WITH ENCRYPTION
AS
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET ANSI_WARNINGS ON;
IF RTRIM(ISNULL(@sCondition, N'')) = N''
    SELECT @sCondition = N'1=2';
DECLARE @sSqlText AS NVARCHAR (MAX);
IF @iTopCount > 0
    SET @sSqlText = N'SELECT TOP ' + CONVERT (NVARCHAR (10), @iTopCount);
ELSE
    SET @sSqlText = N'SELECT ';
-- 查询成品采购合同信息
IF @iContractType = 1
    BEGIN
        SELECT @sSqlText = @sSqlText + N'B.uGUID,B.uGUID AS ummPurchaseContractDtlGUID, B.upbContractHdrGUID,B.usdOrderDtlGUID,A.upbProviderGUID,
		B.ummMaterialGUID,A.sContractNo,B.iOrderNo,C.sProviderFullName as sProviderName,C.sProviderNo,
        A.dContractDate,A.sStatus,VC.sFollowerName, 
        B.sSampleMaterialNo,D.sMaterialName AS sMaterialNameSample ,
        B.nQty,B.sUnit, 
        CONVERT(DECIMAL(18,2),0) AS nDeliveriedQty,
        CONVERT(DECIMAL(18,2),NULL) AS nLessQty,
        CONVERT(DECIMAL(18,2),0) AS nDropClothQty,
        B.dDeliveryDate,
		B.sIsDeliveried, --是否完成
        ';
        IF @bIsDisplayPriceInfo = 1
            SELECT @sSqlText = @sSqlText + N'B.nAddAmount,B.nPrice,B.nAmount,A.sCurrency,A.nAdditionalAmount,';
        SELECT @sSqlText = @sSqlText + N'	A.sReleaseMan,A.dReleaseDate,A.sAuditMan,A.tAuditTime,B.tUpdateTime,B.sUpdateMan,
		b.sRemark,VB.sCompanyName,A.sRemark AS sHdrRemark
		,CONVERT(DATE,NULL) AS N''最新承诺日期''
		,CONVERT(INT,NULL) AS N''延期天数''
		,B.sProviderMaterialNo,D.sSellingState
		,CONVERT(DECIMAL(9,2),0) AS nQualifiedQty	-- 检验合格量
		,CONVERT(DECIMAL(9,2),0) AS nJudgeQty		-- 待判数量
		,CONVERT(DECIMAL(9,2),0) AS nReturnQty		-- 退货数量	
		,CONVERT(DATETIME,0) AS dPreDeliveryDate	-- 承诺日期
		,CONVERT(DATETIME,0) AS dFactDeliveryDate	-- 工厂完成日期
		,CONVERT(DECIMAL(9,2),0) AS nFactDeliveryQty-- 工厂完成数量
		,CONVERT(BIT,0) AS bIncludeSpecialOrder		-- 是否含特殊订单
		,B.nRemainQty								--采购剩余可分配量
		,CONVERT(DECIMAL(9,2),0) AS nUnInspectQty	-- 待检验数量	
		,CONVERT(DECIMAL(9,2),0) AS nTransitQty		-- 在途数量	

		,CONVERT(DECIMAL(9,2),0) AS nPeiAllQty		-- 分配总数量
		,CONVERT(DECIMAL(9,2),0) AS nLessAllQty		-- 剩余总数量

		,ISNULL(B.bB2BProductFinish,0) AS bB2BProductFinish
		,ISNULL(B.bB2BOutFinish,0) AS bB2BOutFinish
		,ISNULL(B.nB2BFinishQty,0) AS nB2BFinishQty,ISNULL(B.bSync,0) AS N''是否上传'',B.tSyncTime AS N''上传时间''		
		,B.sStatus AS sDtlStatus,A.dFirstAuditDate,d.sQualityInfo

		--20220803添加8个字段
		,CONVERT(DECIMAL(9,2),0) AS nUnFPQty	--采购配货待发量
		,CONVERT(DECIMAL(9,2),0) AS nTotalStockQty	 --总库存
		,CONVERT(DECIMAL(9,2),0) AS nUseStockQty	 --可用库存
		,CONVERT(DECIMAL(18,2),0) AS nLotQty	         --工厂完成数量
		,CONVERT(DATETIME,NULL) AS dGetSampledate  --工厂完成日期
		,CONVERT(NVARCHAR(50),NULL) AS sShipPlan        --发货计划
		,CONVERT(NVARCHAR(50),NULL) AS sConSource       --合同来源
		,B.sProductionSchedule      --生产进度
		,B.tProductionScheduleTime   --生产进度更新时间

		--20221021添加两个字段
		,CONVERT(DECIMAL(9,2),0) AS nUnFPQtyKW	--采购配货待发量物控总仓
		,CONVERT(DECIMAL(9,2),0) AS nUnFPQtyHZ	--采购配货待发量杭州仓

		--,CONVERT(BIT,0) AS bIsDeliveried	            --是否分货完成

		--20230523添加
		,CONVERT(INT,0) AS iProductionCycle   --生产周期 
		,CONVERT(DECIMAL(9,2),0) AS nVIPLessAllQty		-- VIP剩余量

		--20230630添加
		,CONVERT(NVARCHAR(1000),NULL) AS sPriceRemark       --供应商报价中的价格说明
		--20231009添加
		,CONVERT(NVARCHAR(1000),NULL) AS sTrackRemark       --采购订单跟踪信息中的最新备注

		--20240126添加，产品等级
		,CONVERT(NVARCHAR(1000),NULL) AS sProductGrade 

		/*注释不需要的字段
		,A.nExchangeRate,B.bIncludeTax,A.nTaxRate,A.nAmount AS nTotalAmount--显示价格信息字段
		,A.sPkgRequest,D.sDescription,D.sComponent,A.sIncurMode,B.sOrderNo
		,OT.dDeliveryDate AS dDeliveryDateOrder,A.nShortPercent,B.sWidth,VD.sFollowerGroupName
		,A.iCompanyID,C.sProviderFullName,B.sConstruction,B.sProviderColorNo,A.sDestination
		,DF.sLinkman AS sDestinationsLinkman,DF.sAddress AS sDestinationAddr
		,ISNULL(DF.sTelephone,DF.sTelephone2) AS sDestinationTelephone
		,CONVERT(DECIMAL(18,2),0) AS nDeliveriedAmount
		,CONVERT(NVARCHAR(50),NULL) AS sDeliveryDesc
		,A.sTradeMode,A.sBalanceType,B.sGMWT,CU.sCustomerName,B.iStepNo,D.sYarnInfo
		,B.nPieces,A.sSignAddress,CONVERT(DECIMAL(9,2),0) AS nInQty-- 已入库量
		,B.sColorNo,CAST(0 AS BIT) AS bOnTimeDelivery	--是否按时交货
		,CAST(0 AS BIT) AS bIsDeliveried,B.bIsLastPurchase,D.sMaterialNoFabric AS sMaterialNo
		,D.sMaterialNameFabric AS sMaterialName,B.sMaterialLot,VV.sSalesName,VA.sSalesGroupName
		,B.sColorName,A.nOverPercent,A.sTrafficMode,A.sFreightPayor,A.sQualityRequest
		,CONVERT(DECIMAL(9,2),0) AS nQualityQty	-- 质扣米数	
		,CONVERT(SMALLDATETIME,NULL) AS dLastStoreInTime
		
		*/
  INTO #tmpContract
  FROM dbo.pbContractHdr A WITH(NOLOCK)
  JOIN dbo.mmPurchaseContractDtl B WITH(NOLOCK) ON A.uGUID = B.upbContractHdrGUID
  LEFT JOIN dbo.pbProvider C WITH(NOLOCK) ON A.upbProviderGUID = C.uGUID
  LEFT JOIN dbo.vwmmMaterialFabricSample D ON b.sSampleMaterialNo = D.sMaterialNo 
  LEFT JOIN dbo.pbSales VV WITH(NOLOCK) ON VV.uGUID = A.upbSalesGUID
  LEFT JOIN dbo.pbSalesGroup VA WITH(NOLOCK) ON VA.uGUID = VV.upbSalesGroupGUID
  LEFT JOIN dbo.smLocalCompany VB WITH(NOLOCK) ON VB.iCompanyID = A.iCompanyID
  LEFT JOIN dbo.pbFollower AS VC(NOLOCK) ON VC.uGUID = A.upbFollowerGUID --AND VC.bUsable = 1
  LEFT JOIN dbo.pbFollowerGroup AS VD WITH(NOLOCK) ON VD.uGUID = VC.upbFollowerGroupGUID --AND VD.bUsable = 1 
  LEFT JOIN dbo.sdOrderHdr AS OD WITH(NOLOCK) ON OD.sOrderNo = B.sOrderNo
  LEFT JOIN dbo.pbCustomer AS CU WITH(NOLOCK) ON CU.uGUID = OD.upbCustomerGUID
  LEFT JOIN dbo.sdOrderDtl AS OT WITH(NOLOCK) ON OT.uGUID = B.usdOrderDtlGUID
  LEFT JOIN dbo.pbProvider DF WITH(NOLOCK) ON DF.sProviderName = A.sDestination
  WHERE A.bUsable = 1 AND ( sContractType =''成品布采购合同'' OR sContractType =''成品布外加工合同'' ) 
       AND (' + @sCondition + N') ';
        IF @sOrderByFields <> N''
            SELECT @sSqlText = @sSqlText + N' ORDER BY ' + @sOrderByFields;
        SELECT @sSqlText = @sSqlText + N'                 
-- 取采购落布数量
--UPDATE A SET nDropClothQty = B.nQty
--FROM #tmpContract A
--JOIN (SELECT A.ummPurchaseContractDtlGUID,SUM(A.nQty) AS nQty
--        FROM DBO.mmFabric A WITH(NOLOCK) 
--        JOIN #tmpContract B ON B.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID 
--		WHERE A.sStatus=''已落布''
--        GROUP BY A.ummPurchaseContractDtlGUID
--) AS B ON B.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID



 --取分配总数量
UPDATE A SET nPeiAllQty = B.nPeiAllQty
FROM #tmpContract A
JOIN (SELECT A.ummPurchaseContractDtlGUID,SUM(A.nQty) AS nPeiAllQty,SUM(A.nRemainQty) AS nLessAllQty
        FROM DBO.sdOrderDistribution A WITH(NOLOCK) 
        JOIN #tmpContract B ON B.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID 
        GROUP BY A.ummPurchaseContractDtlGUID
) AS B ON B.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID


 --取剩余总数量
UPDATE A SET nLessAllQty=B.nLessAllQty
FROM #tmpContract A
JOIN (SELECT A.ummPurchaseContractDtlGUID,SUM(A.nQty) AS nPeiAllQty,SUM(A.nRemainQty) AS nLessAllQty
        FROM DBO.sdOrderDistribution A WITH(NOLOCK) 
        JOIN #tmpContract B ON B.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID 
		WHERE ISNULL(A.bIsDeliveried,0)<>1
        GROUP BY A.ummPurchaseContractDtlGUID
) AS B ON B.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID


-- 取在途到货数量
UPDATE A SET nDropClothQty = M.nQty
FROM #tmpContract A
JOIN (SELECT B.ummPurchaseContractDtlGUID,SUM(B.nQty) AS nQty
        FROM DBO.mmDeliveryHdr B WITH(NOLOCK) 
		JOIN  #tmpContract C WITH(NOLOCK)  ON C.ummPurchaseContractDtlGUID = B.ummPurchaseContractDtlGUID 
		JOIN dbo.pbContractHdr D WITH(NOLOCK) ON D.uGUID = C.upbContractHdrGUID AND D.iCompanyId = B.iCompanyId
        GROUP BY B.ummPurchaseContractDtlGUID
) AS M ON M.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID 

--更新是否含特殊订单
UPDATE #tmpContract SET bIncludeSpecialOrder = 1
FROM #tmpContract A
WHERE EXISTS(SELECT TOP 1 1 
			 FROM dbo.sdOrderDtl B (NOLOCK)
             INNER JOIN dbo.sdOrderDistribution C (NOLOCK) ON C.usdOrderDtlGUID = B.uGUID
			 WHERE C.ummPurchaseContractDtlGUID = A.uGUID AND ISNULL(B.bSpecialOrder,0) = 1)

-- 更新最新一条承诺日期、工厂完成日期、工厂完成数量
UPDATE A SET dFactDeliveryDate = M.dFactDeliveryDate
	,nFactDeliveryQty = M.nFactDeliveryQty
	,dPreDeliveryDate = M.dPreDeliveryDate
FROM #tmpContract A
LEFT JOIN (	SELECT ROW_NUMBER() OVER(PARTITION BY B.ummPurchaseContractDtlGUID ORDER BY B.tTrackTime DESC) AS iIden
			,B.ummPurchaseContractDtlGUID,B.dPreDeliveryDate,B.dFactDeliveryDate,B.nFactDeliveryQty
		FROM dbo.mmPurchaseContractTrackDtl B WITH(NOLOCK) 
		) M ON M.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID AND M.iIden = 1

UPDATE A SET 最新承诺日期 = C.dPreDeliveryDate,延期天数 = datediff(day,A.dDeliveryDate,C.dPreDeliveryDate)
FROM dbo.#tmpContract A
INNER JOIN (SELECT MAX(B.dPreDeliveryDate) AS dPreDeliveryDate,B.ummPurchaseContractDtlGUID 
            FROM dbo.mmPurchaseContractTrackDtl B (NOLOCK)
			GROUP BY B.ummPurchaseContractDtlGUID) C ON C.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID
			

SELECT ISNULL(nQty,0) AS nQty,ISNULL(nAcQty,0) AS nAcQty
,sStatus,bCardFinished,sInspectStatus
,ummPurchaseContractDtlGUID
,ummStoreInTypeGUID
INTO #mmFabric
FROM dbo.mmFabric B (NOLOCK) 
WHERE B.ummPurchaseContractDtlGUID IN (SELECT DISTINCT ummPurchaseContractDtlGUID FROM #tmpContract)

			
-- 更新未检验数量
UPDATE A SET nUnInspectQty = M.nQty
FROM #tmpContract A
JOIN (SELECT SUM(ISNULL(nQty,0)) AS nQty,ummPurchaseContractDtlGUID
	FROM #mmFabric 
	WHERE sStatus=''已落布'' AND bCardFinished=0
	GROUP BY ummPurchaseContractDtlGUID) M ON M.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID

-- 更新检验合格量
UPDATE A SET nQualifiedQty = M.nQty 
FROM #tmpContract A
JOIN (SELECT SUM(ISNULL(nAcqty,0)) AS nQty,ummPurchaseContractDtlGUID
	FROM #mmFabric  
	WHERE sInspectStatus IN (''允收'',''暂收'',''免检'') AND sStatus <> N''已落布''
	AND ummStoreInTypeGUID <> N''5D7042FC-6957-444E-8EC8-9CB10189C688'' --排除销售退货的数据
	GROUP BY ummPurchaseContractDtlGUID) M ON M.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID	


-- 更新待判量
UPDATE A SET nJudgeQty = M.nQty
FROM #tmpContract A
JOIN (SELECT SUM(nQty) AS nQty,ummPurchaseContractDtlGUID
	FROM #mmFabric	
	WHERE sInspectStatus=''待判''
	GROUP BY ummPurchaseContractDtlGUID) M ON M.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID

-- 更新退货数量		
UPDATE A SET nReturnQty = M.nQty
FROM #tmpContract A
JOIN (SELECT SUM(nQty) AS nQty,ummPurchaseContractDtlGUID
	FROM #mmFabric
	WHERE sInspectStatus=''退货''
	GROUP BY ummPurchaseContractDtlGUID) M ON M.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID

DROP TABLE #mmFabric	

---- 更新未检验数量
--UPDATE A SET nUnInspectQty = M.nQty
--FROM #tmpContract A
--JOIN (SELECT SUM(B.nQty) AS nQty,A.ummPurchaseContractDtlGUID
--	FROM #tmpContract A
--	JOIN dbo.mmFabric B (NOLOCK) ON B.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID
--	WHERE B.sStatus=''已落布'' AND B.bCardFinished=0
--	GROUP BY A.ummPurchaseContractDtlGUID) M ON M.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID

---- 更新检验合格量
--UPDATE A SET nQualifiedQty = M.nQty  --,nQualityQty = M.nQualityQty
--FROM #tmpContract A
--JOIN (SELECT SUM(B.nAcqty) AS nQty,SUM(B.nQualityQty) AS nQualityQty ,A.ummPurchaseContractDtlGUID
--	FROM #tmpContract A
--	JOIN dbo.mmFabric B (NOLOCK) ON B.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID
--	WHERE B.sInspectStatus IN (''允收'',''暂收'',''免检'') AND B.sStatus <> N''已落布''
--	AND B.ummStoreInTypeGUID <> N''5D7042FC-6957-444E-8EC8-9CB10189C688'' --排除销售退货的数据
--	GROUP BY A.ummPurchaseContractDtlGUID) M ON M.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID	

---- 更新待判量
--UPDATE A SET nJudgeQty = M.nQty
--FROM #tmpContract A
--JOIN (SELECT SUM(B.nQty) AS nQty,A.ummPurchaseContractDtlGUID
--	FROM #tmpContract A
--	JOIN dbo.mmFabric B (NOLOCK) ON B.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID
--	WHERE B.sInspectStatus=''待判''
--	GROUP BY A.ummPurchaseContractDtlGUID) M ON M.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID

---- 更新已入库量
--UPDATE A SET nInQty = M.nQty
--FROM #tmpContract A
--JOIN (SELECT SUM(B.nQty) AS nQty,A.ummPurchaseContractDtlGUID
--	FROM #tmpContract A
--	JOIN dbo.mmFabric B (NOLOCK) ON B.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID
--	WHERE B.sStatus=''已送布''
--	GROUP BY A.ummPurchaseContractDtlGUID) M ON M.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID

---- 更新退货数量		
--UPDATE A SET nReturnQty = M.nQty
--FROM #tmpContract A
--JOIN (SELECT SUM(B.nQty) AS nQty,A.ummPurchaseContractDtlGUID
--	FROM #tmpContract A
--	JOIN dbo.mmFabric B (NOLOCK) ON B.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID
--	WHERE B.sInspectStatus=''退货''
--	GROUP BY A.ummPurchaseContractDtlGUID) M ON M.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID

UPDATE #tmpContract SET nRemainQty = A.nQty - ISNULL(C.nQty,0) - ISNULL(E.nRemainQty,0) - ISNULL(H.nQty,0)
FROM #tmpContract A
LEFT JOIN (SELECT B.ummPurchaseContractDtlGUID,SUM(B.nQty) AS nQty 
           FROM dbo.sdOrderDistribution B (NOLOCK)
		   WHERE B.ummPurchaseContractDtlGUID IN (SELECT ummPurchaseContractDtlGUID FROM #tmpContract)
           GROUP BY B.ummPurchaseContractDtlGUID) C ON C.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID
LEFT JOIN (SELECT D.ummPurchaseContractDtlGUID,SUM(D.nRemainQty) AS nRemainQty 
           FROM dbo.mmDeliveryHdr D WITH(NOLOCK)
		   WHERE D.ummPurchaseContractDtlGUID IN (SELECT ummPurchaseContractDtlGUID FROM #tmpContract)
		   GROUP BY D.ummPurchaseContractDtlGUID) E ON E.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID
LEFT JOIN (SELECT G.ummPurchaseContractDtlGUID,SUM(F.nQty) AS nQty 
           FROM dbo.mmDeliveryDistribution F WITH(NOLOCK)
           INNER JOIN dbo.mmDeliveryHdr G WITH(NOLOCK) ON G.uGUID = F.ummDeliveryHdrGUID
		   WHERE G.ummPurchaseContractDtlGUID IN (SELECT ummPurchaseContractDtlGUID FROM #tmpContract)
		   AND F.usdOrderDistributionGUID IS NULL
		   GROUP BY G.ummPurchaseContractDtlGUID) H ON H.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID

UPDATE #tmpContract SET nRemainQty = 0 WHERE nRemainQty < 0
';
    END
ELSE
    -- 查询坯布采购合同信息
    IF @iContractType = 0
        BEGIN
            SELECT @sSqlText = @sSqlText + N'                
       B.uGUID, B.uGUID AS ummPurchaseContractDtlGUID,
       B.upbContractHdrGUID,B.usdOrderDtlGUID,A.upbProviderGUID,B.ummMaterialGUID,
       A.sContractNo,B.iOrderNo, C.sProviderFullName as sProviderName,C.sProviderFullName,CU.sCustomerName,A.dContractDate, A.sStatus,
       B.sOrderNo,VV.sSalesName,VA.sSalesGroupName, D.sMaterialNo,D.sMaterialName, B.sConstruction, D.sYarnInfo,
	   D.sRawConstruction, B.sMaterialLot,
       B.nQty,B.sUnit,B.nPieces,A.nOverPercent,A.nShortPercent,
       CONVERT(DECIMAL(18,2),0) AS nDeliveriedQty,
	  --CONVERT(DECIMAL(18,2),0) AS nDeliveriedAmount,
       CONVERT(DECIMAL(18,2),NULL) AS nLessQty,
       CONVERT(DECIMAL(18,2),0) AS nDropClothQty,
       --CONVERT(SMALLDATETIME,NULL) AS dLastStoreInTime,	--最后入库日期
       --CAST(0 AS BIT) AS bOnTimeDelivery,	--是否按时交货
       OD.nQty AS nQtyOrder,
       --CAST(0 AS BIT) AS bIsDeliveried,
       --CONVERT(NVARCHAR(50),NULL) AS sDeliveryDesc,
       B.dDeliveryDate, ';
            IF @bIsDisplayPriceInfo = 1
                SELECT @sSqlText = @sSqlText + N'B.nPrice,B.nCheckPrice,
		CAST( CASE WHEN B.bIsCheck = 0 OR ISNULL(B.bIsCheck,'''') = '''' THEN 0 ELSE B.bIsCheck END AS BIT) AS bIsCheck,
		B.nAmount,B.nAddAmount,A.nAmount AS nTotalAmount,A.nAdditionalAmount,A.sCurrency,A.nExchangeRate,B.bIncludeTax,A.nTaxRate,';
            SELECT @sSqlText = @sSqlText + N'                  
		B.sWidth,B.sGMWT,A.sBalanceType,A.sIncurMode,A.sQualityRequest,A.sPkgRequest,A.sDestination,
		DF.sAddress AS sDestinationAddr,DF.sLinkman AS sDestinationsLinkman,
		ISNULL(DF.sTelephone,DF.sTelephone2) AS sDestinationTelephone,B.bIsLastPurchase,B.iStepNo,A.sReleaseMan,
		A.dReleaseDate,A.sAuditMan,A.tAuditTime,b.sRemark,A.iCompanyID,VB.sCompanyName,A.sRemark AS sHdrRemark,
		D.sDescription, D.sComponent,D.sQualityInfo
  INTO #tmpContract
  FROM dbo.pbContractHdr A WITH(NOLOCK)
  JOIN dbo.mmPurchaseContractDtl B WITH(NOLOCK) ON A.uGUID = B.upbContractHdrGUID
  LEFT JOIN dbo.pbProvider C WITH(NOLOCK) ON A.upbProviderGUID = C.uGUID
  LEFT JOIN dbo.vwmmMaterialFabric D ON B.ummMaterialGUID = D.uGUID
  LEFT JOIN dbo.pbSales VV WITH(NOLOCK) ON VV.uGUID = A.upbSalesGUID
  LEFT JOIN dbo.pbSalesGroup VA WITH(NOLOCK) ON VA.uGUID = VV.upbSalesGroupGUID
  LEFT JOIN dbo.smLocalCompany VB WITH(NOLOCK) ON VB.iCompanyID = A.iCompanyID 
  LEFT JOIN dbo.pbFollower AS VC (NOLOCK) ON VC.uGUID = A.upbFollowerGUID AND VC.bUsable = 1 
  LEFT JOIN dbo.pbFollowerGroup AS VD WITH(NOLOCK) ON VD.uGUID = VC.upbFollowerGroupGUID AND VD.bUsable = 1  
  LEFT JOIN dbo.sdOrderHdr AS OD WITH(NOLOCK) ON OD.sOrderNo = B.sOrderNo
  LEFT JOIN dbo.pbCustomer AS CU WITH(NOLOCK) ON CU.uGUID = OD.upbCustomerGUID
  LEFT JOIN dbo.pbProvider DF WITH(NOLOCK) ON DF.sProviderName = A.sDestination
  WHERE A.bUsable = 1 AND sContractType =''坯布采购合同''
       AND (' + @sCondition + N') ';
            IF @sOrderByFields <> N''
                SELECT @sSqlText = @sSqlText + N' ORDER BY ' + @sOrderByFields;
        END
    ELSE
        -- 查询原纱采购合同信息
        IF @iContractType = 2
            BEGIN
                SELECT @sSqlText = @sSqlText + N'                        
       B.uGUID, B.uGUID AS ummPurchaseContractDtlGUID, B.upbContractHdrGUID,B.usdOrderDtlGUID,A.upbProviderGUID,B.ummMaterialGUID,
       A.sContractNo,B.iOrderNo, C.sProviderFullName as sProviderName,C.sProviderFullName,A.dContractDate,A.sStatus, B.sOrderNo,VV.sSalesName,VA.sSalesGroupName,
       VC.sFollowerName, VD.sFollowerGroupName, D.sMaterialNo,D.sMaterialName,B.nQty,B.sUnit, B.nPieces,
       A.nOverPercent,A.nShortPercent,
       CONVERT(DECIMAL(18,2),0) AS nDeliveriedQty,
	   --CONVERT(DECIMAL(18,2),0) AS nDeliveriedAmount,
       CONVERT(DECIMAL(18,2),NULL) AS nLessQty,
	   CONVERT(DECIMAL(18,2),0) AS nDropClothQty,
       --CAST(0 AS BIT) AS bIsDeliveried,
       --CONVERT(NVARCHAR(50),NULL) AS sDeliveryDesc,
       --CONVERT(SMALLDATETIME,NULL) AS dLastStoreInTime,	--最后入库日期
       --CAST(0 AS BIT) AS bOnTimeDelivery,	--是否按时交货
       B.dDeliveryDate, B.sMaterialLot,';
                IF @bIsDisplayPriceInfo = 1
                    SELECT @sSqlText = @sSqlText + N'B.nPrice,B.nAmount,B.nAddAmount,A.nAmount AS nTotalAmount,
		A.nAdditionalAmount,A.sCurrency,A.nExchangeRate,B.bIncludeTax,A.nTaxRate,';
                SELECT @sSqlText = @sSqlText + N'                      
       A.sBalanceType,A.sTradeMode,A.sTrafficMode,A.sIncurMode,
       A.sFreightPayor,A.sQualityRequest,A.sPkgRequest,
       A.sDestination,DF.sAddress AS sDestinationAddr,DF.sLinkman AS sDestinationsLinkman,
	   ISNULL(DF.sTelephone,DF.sTelephone2) AS sDestinationTelephone,
	   A.sSignAddress,B.bIsLastPurchase,B.iStepNo,A.sReleaseMan,A.dReleaseDate,
       A.sAuditMan,A.tAuditTime,b.sRemark,A.iCompanyID,VB.sCompanyName,A.sContractType,A.sRemark AS sHdrRemark,A.tPrintTime
       ,D.sDescription, D.sComponent,B.nDiff01, B.nDiff02, B.nDiff03, B.nDiff04, B.nDiff05,
       B.sDiff01, B.sDiff02, B.sDiff03,A.sContractArticle,VE.sCustomerName,E.nQty AS nOrderQty,
	   E.sUnit AS sOrderUnit,VF.sMaterialNo AS sMaterialNoFabric
  INTO #tmpContract
  FROM dbo.pbContractHdr A WITH(NOLOCK)
  JOIN dbo.mmPurchaseContractDtl B WITH(NOLOCK) ON A.uGUID = B.upbContractHdrGUID
  LEFT JOIN dbo.sdOrderHdr E WITH(NOLOCK) ON E.sOrderNo = B.sOrderNo
  LEFT JOIN dbo.pbProvider C WITH(NOLOCK) ON A.upbProviderGUID = C.uGUID
  LEFT JOIN dbo.vwmmMaterialYarn D ON B.ummMaterialGUID = D.uGUID
  LEFT JOIN dbo.pbSales VV WITH(NOLOCK) ON VV.uGUID = A.upbSalesGUID
  LEFT JOIN dbo.pbSalesGroup VA WITH(NOLOCK) ON VA.uGUID = VV.upbSalesGroupGUID  
  LEFT JOIN dbo.smLocalCompany VB WITH(NOLOCK) ON VB.iCompanyID = A.iCompanyID
  LEFT JOIN dbo.pbFollower AS VC (NOLOCK) ON VC.uGUID = A.upbFollowerGUID AND VC.bUsable = 1   
  LEFT JOIN dbo.pbFollowerGroup AS VD WITH(NOLOCK) ON VD.uGUID = VC.upbFollowerGroupGUID AND VD.bUsable = 1 
  LEFT JOIN dbo.pbCustomer VE WITH(NOLOCK) ON VE.uGUID = E.upbCustomerGUID
  LEFT JOIN dbo.mmMaterial VF WITH(NOLOCK) ON VF.uGUID = E.ummMaterialGUID
  LEFT JOIN dbo.pbProvider DF WITH(NOLOCK) ON DF.sProviderName = A.sDestination
  WHERE A.bUsable = 1 AND sContractType =''原纱采购合同''
       AND (' + @sCondition + N') ';
                IF @sOrderByFields <> N''
                    SELECT @sSqlText = @sSqlText + N' ORDER BY ' + @sOrderByFields;
            END
        ELSE
            -- 查询色纱采购合同信息
            IF @iContractType = 3
                BEGIN
                    SELECT @sSqlText = @sSqlText + N'                      
	B.uGUID, B.uGUID AS ummPurchaseContractDtlGUID, B.upbContractHdrGUID,B.usdOrderDtlGUID,A.upbProviderGUID,B.ummMaterialGUID,
	A.sContractNo,B.iOrderNo, C.sProviderFullName as sProviderName,C.sProviderFullName,A.dContractDate,A.sStatus, B.sOrderNo,VV.sSalesName,VA.sSalesGroupName,
	VC.sFollowerName, VD.sFollowerGroupName, D.sMaterialNo,D.sMaterialName,B.sColorNo,B.sColorName,B.nQty,B.sUnit, B.nPieces,
	A.nOverPercent,A.nShortPercent,
	CONVERT(DECIMAL(18,2),0) AS nDeliveriedQty,
	--CONVERT(DECIMAL(18,2),0) AS nDeliveriedAmount,
	CONVERT(DECIMAL(18,2),NULL) AS nLessQty,
	VERT(DECIMAL(18,2),0) AS nDropClothQty,
	--CAST(0 AS BIT) AS bIsDeliveried,
	--CONVERT(NVARCHAR(50),NULL) AS sDeliveryDesc,
	--CONVERT(SMALLDATETIME,NULL) AS dLastStoreInTime,	--最后入库日期
	--CAST(0 AS BIT) AS bOnTimeDelivery,	--是否按时交货
	B.dDeliveryDate, B.sMaterialLot, B.sConstruction, B.sWidth,B.sGMWT,';
                    IF @bIsDisplayPriceInfo = 1
                        SELECT @sSqlText = @sSqlText + N'B.nPrice,B.nAmount,B.nAddAmount,A.nAmount AS nTotalAmount,
		A.nAdditionalAmount,A.sCurrency,A.nExchangeRate,B.bIncludeTax,A.nTaxRate,';
                    SELECT @sSqlText = @sSqlText + N'                         
       A.sBalanceType,A.sTradeMode,A.sTrafficMode,A.sIncurMode,
       A.sFreightPayor,A.sQualityRequest,A.sPkgRequest,
       A.sDestination,DF.sAddress AS sDestinationAddr,DF.sLinkman AS sDestinationsLinkman,
	   ISNULL(DF.sTelephone,DF.sTelephone2) AS sDestinationTelephone,
	   A.sSignAddress,B.bIsLastPurchase,B.iStepNo,A.sReleaseMan,A.dReleaseDate,
       A.sAuditMan,A.tAuditTime,b.sRemark,A.iCompanyID,VB.sCompanyName,A.sRemark AS sHdrRemark,A.sContractType
       ,D.sDescription, D.sComponent
  INTO #tmpContract
  FROM dbo.pbContractHdr A WITH(NOLOCK)
  JOIN dbo.mmPurchaseContractDtl B WITH(NOLOCK) ON A.uGUID = B.upbContractHdrGUID
  LEFT JOIN dbo.pbProvider C WITH(NOLOCK) ON A.upbProviderGUID = C.uGUID
  LEFT JOIN dbo.vwmmMaterialYarn D ON B.ummMaterialGUID = D.uGUID
  LEFT JOIN dbo.pbSales VV WITH(NOLOCK) ON VV.uGUID = A.upbSalesGUID
  LEFT JOIN dbo.pbSalesGroup VA WITH(NOLOCK) ON VA.uGUID = VV.upbSalesGroupGUID  
  LEFT JOIN dbo.smLocalCompany VB WITH(NOLOCK) ON VB.iCompanyID = A.iCompanyID
  LEFT JOIN dbo.pbFollower AS VC (NOLOCK) ON VC.uGUID = A.upbFollowerGUID AND VC.bUsable = 1   
  LEFT JOIN dbo.pbFollowerGroup AS VD WITH(NOLOCK) ON VD.uGUID = VC.upbFollowerGroupGUID AND VD.bUsable = 1
  LEFT JOIN dbo.pbProvider DF WITH(NOLOCK) ON DF.sProviderName = A.sDestination  
  WHERE A.bUsable = 1 AND sContractType =''色纱采购合同''
       AND (' + @sCondition + N') ';
                    IF @sOrderByFields <> N''
                        SELECT @sSqlText = @sSqlText + N' ORDER BY ' + @sOrderByFields;
                END
            ELSE
                -- 不指定合同类型
                BEGIN
                    SELECT @sSqlText = @sSqlText + N'                             
		B.uGUID, B.uGUID AS ummPurchaseContractDtlGUID,B.upbContractHdrGUID,B.usdOrderDtlGUID,A.upbProviderGUID,B.ummMaterialGUID,
		A.sContractNo,B.iOrderNo, C.sProviderFullName as sProviderName,C.sProviderFullName,C.sProviderNo,A.dContractDate, A.sStatus,			
		B.sOrderNo,VV.sSalesName,VA.sSalesGroupName,
		VC.sFollowerName, VD.sFollowerGroupName,B.sSampleMaterialNo,
		E.sMaterialNo,E.sMaterialName,
		D.sMaterialName as sMaterialNameSample ,B.sColorNo,B.sColorName,
		B.nQty,B.sUnit, B.nPieces,A.nOverPercent,A.nShortPercent,
		CONVERT(DECIMAL(18,2),0) AS nDeliveriedQty,
		--CONVERT(DECIMAL(18,2),0) AS nDeliveriedAmount,
		CONVERT(DECIMAL(18,2),NULL) AS nLessQty,
		CONVERT(DECIMAL(18,2),0) AS nDropClothQty,
		B.dDeliveryDate, 
		--CAST(0 AS BIT) AS bIsDeliveried,
		--CONVERT(NVARCHAR(50),NULL) AS sDeliveryDesc,
		--CONVERT(SMALLDATETIME,NULL) AS dLastStoreInTime,	--最后入库日期
		--CAST(0 AS BIT) AS bOnTimeDelivery,	--是否按时交货
		B.sMaterialLot, D.sComponent,B.sConstruction, ISNULL(D.sYarnInfo,E.sYarnInfo) AS sYarnInfo,B.sWidth,B.sGMWT,
		D.sDescription,';
                    IF @bIsDisplayPriceInfo = 1
                        SELECT @sSqlText = @sSqlText + N'B.nPrice,B.nAmount,B.nAddAmount,A.nAmount AS nTotalAmount,
		A.nAdditionalAmount,A.sCurrency,A.nExchangeRate,B.bIncludeTax,A.nTaxRate,';
                    SELECT @sSqlText = @sSqlText + N'                         
       A.sBalanceType,A.sTradeMode,A.sTrafficMode,A.sIncurMode,
       A.sFreightPayor,A.sQualityRequest,A.sPkgRequest,
       A.sDestination,DF.sAddress AS sDestinationAddr,DF.sLinkman AS sDestinationsLinkman,
	   ISNULL(DF.sTelephone,DF.sTelephone2) AS sDestinationTelephone,
	   A.sSignAddress,B.bIsLastPurchase,B.iStepNo,A.sReleaseMan,A.dReleaseDate,
       A.sAuditMan,A.tAuditTime,b.sRemark,A.iCompanyID,VB.sCompanyName,A.sRemark AS sHdrRemark,A.sContractType
  INTO #tmpContract
  FROM dbo.pbContractHdr A WITH(NOLOCK)
  JOIN dbo.mmPurchaseContractDtl B WITH(NOLOCK) ON A.uGUID = B.upbContractHdrGUID
  LEFT JOIN dbo.pbProvider C WITH(NOLOCK) ON A.upbProviderGUID = C.uGUID
  LEFT JOIN dbo.vwmmMaterialFabricSample D WITH(NOLOCK) ON b.sSampleMaterialNo = D.sMaterialNo
  LEFT JOIN dbo.vwmmMaterialFabric E WITH(NOLOCK) ON B.ummMaterialGUID = E.uGUID
  LEFT JOIN dbo.pbSales VV WITH(NOLOCK) ON VV.uGUID = A.upbSalesGUID
  LEFT JOIN dbo.pbSalesGroup VA WITH(NOLOCK) ON VA.uGUID = VV.upbSalesGroupGUID
  LEFT JOIN dbo.smLocalCompany VB WITH(NOLOCK) ON VB.iCompanyID = A.iCompanyID
  LEFT JOIN dbo.pbFollower AS VC (NOLOCK) ON VC.uGUID = A.upbFollowerGUID AND VC.bUsable = 1  
  LEFT JOIN dbo.pbFollowerGroup AS VD WITH(NOLOCK) ON VD.uGUID = VC.upbFollowerGroupGUID AND VD.bUsable = 1
  LEFT JOIN dbo.pbProvider DF WITH(NOLOCK) ON DF.sProviderName = A.sDestination  
  WHERE A.bUsable = 1 AND (' + @sCondition + N') ';
                    IF @sOrderByFields <> N''
                        SELECT @sSqlText = @sSqlText + N' ORDER BY ' + @sOrderByFields;
                END
----更新交货金额=已交货数量*单价
--IF @bIsDisplayPriceInfo = 1 
--	SELECT @sSqlText = @sSqlText + N'
--	UPDATE #tmpContract SET nDeliveriedAmount = ISNULL(nDeliveriedQty,0) * ISNULL(nPrice,0)'
SELECT @sSqlText = @sSqlText + N'
---- 取采购落布数量            
--UPDATE A SET nDropClothQty = B.nQty
--FROM #tmpContract A
--JOIN (SELECT A.ummPurchaseContractDtlGUID,SUM(A.nQty) AS nQty
--		FROM DBO.mmFabric A WITH(NOLOCK) 
--		JOIN #tmpContract B ON B.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID 
--        WHERE A.sStatus=''已落布''
--        GROUP BY A.ummPurchaseContractDtlGUID
--) AS B ON B.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID

---- 更新到货数量
--UPDATE A SET A.nDeliveriedQty = B.nInQty
--FROM #tmpContract A
--JOIN (SELECT ummPurchaseContractDtlGUID,SUM(nInQty) AS nInQty
--	FROM (SELECT MD.ummPurchaseContractDtlGUID,ISNULL((CASE WHEN P.sUnit=''M'' 
--		THEN nInLengthM WHEN P.sUnit=''YD'' THEN nInLengthYD ELSE nInWeight END),0) AS nInQty
--		FROM dbo.mmInHdr MH
--		JOIN mmInDtl MD ON MH.uGUID=MD.ummInHdrGUID
--		JOIN mmStoreInType SI ON MH.ummStoreInTypeGUID=SI.uGUID
--		JOIN #tmpContract P ON P.uGUID=MD.ummPurchaseContractDtlGUID
--        WHERE (SI.sInTypeCode = ''FromPurchase'' OR SI.sInTypeCode=''FromPurchaseDire'')
--			AND MH.sStoreInStatus =''CFM''
--	UNION ALL
--	SELECT MD.ummPurchaseContractDtlGUID,-ISNULL((CASE WHEN P.sUnit=''M'' 
--	THEN nOutLengthM WHEN P.sUnit=''YD'' THEN nOutLengthM ELSE nOutWeight END),0) AS nInQty       
--	FROM dbo.mmOutHdr OH 
--	JOIN dbo.mmOutDtl OD ON OH.uGUID=OD.ummOutHdrGUID
--	JOIN dbo.mmStoreOutType SO ON OH.ummStoreOutTypeGUID=SO.uGUID
--	JOIN dbo.mmInDtl MD ON OD.ummInDtlGUID=MD.uGUID
--	JOIN #tmpContract P ON P.uGUID=MD.ummPurchaseContractDtlGUID
--	WHERE SO.sOutTypeCode = ''ToPurchaseBack'' AND P.uGUID=MD.ummPurchaseContractDtlGUID
--		AND OH.sStoreOutStatus =''CFM''
--	) AS M GROUP BY ummPurchaseContractDtlGUID
--) AS B ON A.uGUID = B.ummPurchaseContractDtlGUID 
	
----更新最后入库日期
--UPDATE A
--SET	dLastStoreInTime=B.tStoreInTime
--FROM #tmpContract A
--JOIN (SELECT MAX(A1.tStoreInTime) AS tStoreInTime,B1.ummPurchaseContractDtlGUID 
--	FROM DBO.mmInHdr A1 WITH(NOLOCK) 
--	JOIN DBO.mmInDtl B1 WITH(NOLOCK) ON B1.ummInHdrGUID=A1.uGUID
--	GROUP BY B1.ummPurchaseContractDtlGUID
--	)B ON  B.ummPurchaseContractDtlGUID=A.uGUID
    
-- 更新欠数
UPDATE #tmpContract 
SET nLessQty = nQty - nQualifiedQty
	--,nInQty = nQualifiedQty + nReturnQty

---- 更新是否到货完成
--UPDATE A
--SET bIsDeliveried = CASE WHEN nDeliveriedQty>= nQty * (1- ISNULL(nShortPercent,0)/100) THEN 1 ELSE 0 END
--FROM #tmpContract A

--UPDATE #tmpContract 
--SET sDeliveryDesc = CASE WHEN nDeliveriedQty > nQty * (1+ ISNULL(nOverPercent,0)/100) THEN N''交货超出合同数量''
--WHEN bIsDeliveried = 1 THEN N''交货数量正常''
--WHEN nDeliveriedQty >0 THEN N''交货未完成''
--ELSE N''未交货'' END
    
---- 更新是否按时交货
--UPDATE #tmpContract 
--SET bOnTimeDelivery = CASE WHEN (dLastStoreInTime<= dDeliveryDate) THEN 1 ELSE 0 END  
--WHERE bIsDeliveried = 1

-- 更新采购配货待发量
--UPDATE A 
--SET nUnFPQty = B.nPHDQty - C.nFHQty 
--FROM #tmpContract A
--JOIN (SELECT SUM(A.nQty) AS nPHDQty,a.ummPurchaseContractDtlGUID
--      FROM dbo.sdArrivalNoticeDtl A WITH(NOLOCK)  
--	  GROUP BY A.ummPurchaseContractDtlGUID ) B ON B.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID
--JOIN (SELECT SUM(C.nQty) AS nFHQty,A.ummPurchaseContractDtlGUID
--      FROM mmDeliveryDistribution C WITH(NOLOCK)
--      JOIN dbo.sdOrderDistribution A WITH(NOLOCK) ON A.uGUID = C.usdOrderDistributionGUID 
--	  GROUP BY A.ummPurchaseContractDtlGUID ) C ON C.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID

UPDATE A 
SET nUnFPQty = isnull(B.nPHDQty,0) - isnull(C.nFHQty,0) 
FROM #tmpContract A
LEFT JOIN (SELECT SUM(A.nQty) as nPHDQty,A.ummPurchaseContractDtlGUID
	  FROM dbo.sdOrderDistribution A WITH(NOLOCK)
      INNER JOIN dbo.sdOrderDtl B WITH(NOLOCK) ON B.uGUID = A.usdOrderDtlGUID
      INNER JOIN dbo.sdOrderHdr C WITH(NOLOCK) ON C.uGUID = B.usdOrderHdrGUID
      WHERE C.sOrderType <> N''C ''
      GROUP BY A.ummPurchaseContractDtlGUID,C.sOrderType) B ON B.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID

LEFT JOIN (SELECT SUM(C.nQty) AS nFHQty,A.ummPurchaseContractDtlGUID
      FROM mmDeliveryDistribution C WITH(NOLOCK)
      JOIN dbo.sdOrderDistribution A WITH(NOLOCK) ON A.uGUID = C.usdOrderDistributionGUID 
	  GROUP BY A.ummPurchaseContractDtlGUID ) C ON C.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID


--物控总仓
UPDATE A 
SET nUnFPQtyKW = isnull(B.nPHDQty,0) - isnull(C.nFHQty,0) 
FROM #tmpContract A
LEFT JOIN (SELECT SUM(A.nQty) as nPHDQty,A.ummPurchaseContractDtlGUID
	  FROM dbo.sdOrderDistribution A WITH(NOLOCK)
      INNER JOIN dbo.sdOrderDtl B WITH(NOLOCK) ON B.uGUID = A.usdOrderDtlGUID
      INNER JOIN dbo.sdOrderHdr C WITH(NOLOCK) ON C.uGUID = B.usdOrderHdrGUID
      WHERE C.sOrderType <> N''C '' and B.sArea = ''物控总仓''
      GROUP BY A.ummPurchaseContractDtlGUID,C.sOrderType) B ON B.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID

LEFT JOIN (SELECT SUM(C.nQty) AS nFHQty,A.ummPurchaseContractDtlGUID
      FROM mmDeliveryDistribution C WITH(NOLOCK)
      JOIN dbo.sdOrderDistribution A WITH(NOLOCK) ON A.uGUID = C.usdOrderDistributionGUID
	  JOIN dbo.sdOrderDtl D WITH(NOLOCK) ON D.uGUID = A.usdOrderDtlGUID 
	  WHERE D.sArea = ''物控总仓'' 
	  GROUP BY A.ummPurchaseContractDtlGUID ) C ON C.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID


--杭州仓
UPDATE A 
SET nUnFPQtyHZ = isnull(B.nPHDQty,0) - isnull(C.nFHQty,0) 
FROM #tmpContract A
LEFT JOIN (SELECT SUM(A.nQty) as nPHDQty,A.ummPurchaseContractDtlGUID
	  FROM dbo.sdOrderDistribution A WITH(NOLOCK)
      INNER JOIN dbo.sdOrderDtl B WITH(NOLOCK) ON B.uGUID = A.usdOrderDtlGUID
      INNER JOIN dbo.sdOrderHdr C WITH(NOLOCK) ON C.uGUID = B.usdOrderHdrGUID
      WHERE C.sOrderType <> N''C '' and B.sArea = ''杭州仓''
      GROUP BY A.ummPurchaseContractDtlGUID,C.sOrderType) B ON B.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID

LEFT JOIN (SELECT SUM(C.nQty) AS nFHQty,A.ummPurchaseContractDtlGUID
      FROM mmDeliveryDistribution C WITH(NOLOCK)
      JOIN dbo.sdOrderDistribution A WITH(NOLOCK) ON A.uGUID = C.usdOrderDistributionGUID
	  JOIN dbo.sdOrderDtl D WITH(NOLOCK) ON D.uGUID = A.usdOrderDtlGUID 
	  WHERE D.sArea = ''杭州仓''  
	  GROUP BY A.ummPurchaseContractDtlGUID ) C ON C.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID



-- 更新总库存
UPDATE A 
SET nTotalStockQty = B.nTotalStockQty 
FROM #tmpContract A
JOIN (SELECT SUM(a.nStockQty) AS nTotalStockQty ,a.sSampleMaterialNo
      FROM dbo.vwmmInStore a
      WHERE a.nStockQty > 0 
	  GROUP BY a.sSampleMaterialNo ) B ON B.sSampleMaterialNo = A.sSampleMaterialNo


-- 更新可用库存
UPDATE A 
SET nUseStockQty = B.nUseStockQty 
FROM #tmpContract A
JOIN (SELECT SUM(dbo.fnpbGetRealStock(A.ummInDtlGUID))  AS nUseStockQty ,a.sSampleMaterialNo
      FROM dbo.vwmmInStore a
      WHERE a.nStockQty > 0  AND  a.sArea in (''物控总仓'',''杭州仓'' )
	  GROUP BY a.sSampleMaterialNo ) B ON B.sSampleMaterialNo = A.sSampleMaterialNo


-- 工厂完成数量
UPDATE A 
SET nLotQty = B.nLotQty ,dGetSampledate = B.dGetSampledate, sShipPlan = B.sShipPlan
FROM #tmpContract A
JOIN (SELECT SUM(isnull(nLotQty,0)) AS nLotQty ,MAX(dGetSampledate) AS dGetSampledate ,MAX(sShipPlan) AS  sShipPlan
       ,A2.sContractNo,A2.sSampleMaterialNo
      FROM  [ZhidaLog].[dbo].[Zhida_InspectionRecord] A2
      where  sCheckResult IN (''二等'',''一等'')
	  GROUP BY A2.sContractNo,A2.sSampleMaterialNo
      ) B ON B.sContractNo = A.sContractNo AND B.sSampleMaterialNo=A.sSampleMaterialNo


-- 更新合同来源
UPDATE A 
SET sConSource = B.sConSource 
FROM #tmpContract A
JOIN (SELECT ISNULL(A2.sFromType,''环思ERP'') AS sConSource,A2.sContractNo
      FROM dbo.pbContractHdr A2  WITH(NOLOCK) 
      WHERE EXISTS(SELECT TOP 1 1 FROM #tmpContract A1 WHERE A1.sContractNo=A2.sContractNo )
	  ) B ON B.sContractNo = A.sContractNo






----更新采购合同明细状态
UPDATE B 
SET sStatus = ''完成'' 
FROM #tmpContract A
JOIN dbo.mmPurchaseContractDtl B WITH(NOLOCK) ON B.uGUID =A.ummPurchaseContractDtlGUID
JOIN dbo.pbContractHdr C WITH(NOLOCK) ON C.uGUID = B.upbContractHdrGUID
where A.sDtlStatus <> ''完成'' and   A.nQualifiedQty + A.nReturnQty >= A.nQty  AND C.iCompanyID <>64


----更新采购合同明细状态
UPDATE A 
SET sDtlStatus = ''完成'' 
FROM #tmpContract A
JOIN dbo.mmPurchaseContractDtl B WITH(NOLOCK) ON B.uGUID =A.ummPurchaseContractDtlGUID
JOIN dbo.pbContractHdr C WITH(NOLOCK) ON C.uGUID = B.upbContractHdrGUID
where A.sDtlStatus <> ''完成'' and   A.nQualifiedQty + A.nReturnQty >= A.nQty  AND C.iCompanyID <>64


--更新产品生产周期20230523添加
UPDATE A 
SET iProductionCycle = B.iProductionCycle 
FROM #tmpContract A
JOIN DBO.sdProviderQuote B WITH(NOLOCK) ON B.sSampleMaterialNo=A.sSampleMaterialNo And B.bUsable =1 and A.upbProviderGUID = B.upbProviderGUID


----更新供应商报价中的价格说明20230630添加
--UPDATE A 
--SET sPriceRemark = (select TOP 1 B.sPriceRemark
--	  from DBO.sdProviderQuote B WITH(NOLOCK) 
--      join #tmpContract A ON B.sSampleMaterialNo=A.sSampleMaterialNo And B.bUsable =1 and A.upbProviderGUID = B.upbProviderGUID
--	  where isnull(B.sPriceRemark,'''')<>''''
--	  order by b.dEffectiveDate DESC
--	  ) 
--FROM #tmpContract A 

 --更新供应商报价中的价格说明20230630添加
select ROW_NUMBER() OVER (PARTITION BY B.upbProviderGUID,b.sSampleMaterialNo ORDER BY dEffectiveDate DESC ) AS iRow
,B.upbProviderGUID,b.sSampleMaterialNo,dEffectiveDate,sPriceRemark
INTO #AA
from DBO.sdProviderQuote B WITH(NOLOCK) 
where isnull(B.sPriceRemark,'''')<>'''' AND b.bUsable=1

DELETE FROM #AA WHERE iRow<>1


UPDATE A 
SET sPriceRemark = B.sPriceRemark
FROM #tmpContract A 
JOIN #AA B ON B.sSampleMaterialNo=A.sSampleMaterialNo AND B.upbProviderGUID=A.upbProviderGUID



select ROW_NUMBER() OVER (PARTITION BY B.ummPurchaseContractDtlGUID ORDER BY tTrackTime DESC ) AS iRow
,B.ummPurchaseContractDtlGUID,B.tTrackTime,B.sRemark
INTO #BB
from DBO.mmPurchaseContractTrackDtl B WITH(NOLOCK) 
where isnull(B.sRemark,'''')<>''''

DELETE FROM #BB WHERE iRow<>1



UPDATE A 
SET sTrackRemark = isnull(B.sRemark,'''')
FROM #tmpContract A 
JOIN #BB B ON  B.ummPurchaseContractDtlGUID=A.ummPurchaseContractDtlGUID


--更新产品等级

--UPDATE A 
--SET sProductGrade = B.sProductGrade 
--FROM #tmpContract A
--JOIN (	SELECT sMaterialNo,MAX(dShipdate) dShipdate,sProductGrade
--	    FROM [ZhidaLog].[dbo].[Zhida_PartSellerGrade]
--	    GROUP BY sMaterialNo,sProductGrade
--      ) B ON B.sMaterialNo=A.sSampleMaterialNo

SELECT A.*
INTO #PartSellerGrade
FROM [ZhidaLog].[dbo].[Zhida_PartSellerGrade] A
JOIN (
	SELECT sMaterialNo,MAX(dShipdate) dShipdate
	FROM [ZhidaLog].[dbo].[Zhida_PartSellerGrade]
	GROUP BY sMaterialNo
	) B ON A.sMaterialNo = B.sMaterialNo AND A.dShipdate = B.dShipdate 

update #tmpContract
set sProductGrade=b.sProductGrade
from #tmpContract a
left join #PartSellerGrade b on A.sSampleMaterialNo = B.sMaterialNo


--UPDATE A 
--SET sTrackRemark = (SELECT TOP 1 a.sRemark
--      FROM dbo.mmPurchaseContractTrackDtl A WITH(NOLOCK)
--	  join #tmpContract B ON B.ummPurchaseContractDtlGUID = a.ummPurchaseContractDtlGUID
--	  ORDER BY A.tTrackTime DESC
--	  )
--FROM #tmpContract A 


--更新VIP剩余总数量
 --取剩余总数量
UPDATE A SET nVIPLessAllQty=B.nVIPLessAllQty
FROM #tmpContract A
JOIN (SELECT A.ummPurchaseContractDtlGUID,SUM(A.nRemainQty) AS nVIPLessAllQty
        FROM DBO.sdOrderDistribution A WITH(NOLOCK) 
		INNER JOIN dbo.sdOrderDtl B WITH(NOLOCK) ON B.uGUID = A.usdOrderDtlGUID
        INNER JOIN dbo.sdOrderHdr C WITH(NOLOCK) ON C.uGUID = B.usdOrderHdrGUID
        LEFT JOIN dbo.pbCustomer D WITH(NOLOCK) ON D.uGUID = C.upbCustomerGUID
        JOIN #tmpContract F ON F.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID 
		WHERE ISNULL(A.bIsDeliveried,0)<>1 AND D.sCustomerNo =''105621'' --全友家私有限公司
        GROUP BY A.ummPurchaseContractDtlGUID
) AS B ON B.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID




---- 是否分货完成
--UPDATE A 
--SET bIsDeliveried = B.bIsDeliveried 
--FROM #tmpContract A
--JOIN (SELECT CASE  WHEN SUM(A2.nRemainQty) = 0 THEN 1 ELSE 0 END as bIsDeliveried ,A2.ummPurchaseContractDtlGUID
--      FROM  dbo.sdOrderDistribution A2 WITH(NOLOCK)
--	  GROUP BY A2.ummPurchaseContractDtlGUID
--	  ) B ON B.ummPurchaseContractDtlGUID = A.ummPurchaseContractDtlGUID



--1.采购配货待发量=nUnFPQty
--2.总库存=nTotalStockQty
--3.可用库存=nUseStockQty
--4.工厂完成数量=nLotQty
--5.工厂完成日期=dGetSampledate
--6.发货计划=sShipPlan
--7.合同来源=sConSource
--8.是否分货完成=bIsDeliveried


--SELECT * FROM #tmpContract ORDER BY sOrderNo,iStepNo,sContractNo,iOrderNo
SELECT * FROM #tmpContract ORDER BY sContractNo,iOrderNo

DROP TABLE #tmpContract
 ';
EXECUTE (@sSqlText);
PRINT @sSqlText;
/*
直接运行 此sql
*/
DECLARE @cond AS NVARCHAR (MAX) = N'1=1 AND B.sSampleMaterialNo = ''LAURA-68'' AND A.dContractDate >= ''2026-01-01''';
DECLARE @order AS NVARCHAR (100) = N'A.tCreateTime DESC';
EXECUTE dbo.spmmPurchaseContractQuery 1, @cond, 0, 1000, @order;


/*
EXEC dbo.spmmPurchaseContractQuery 1,'1=1',0,1000,'A.tCreateTime DESC '
*/