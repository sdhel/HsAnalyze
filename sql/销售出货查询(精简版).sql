SELECT   H.tConfirmTime,
         H.sStoreOutNo,
         O.[sStoreOutType],
         D.sOrderNo,
         T.sOrderTypeName,
         C.sCustomerName,
         CONVERT (NVARCHAR (20), '') AS 客户级别,
         CONVERT (DECIMAL (18, 2), 0) AS 近1年销售金额,
         I.sSampleMaterialNo,
         F.sProductBitType,
         F.sSellingState AS sSellingState1,
         CONVERT (NVARCHAR (10), '') AS sProductGrade /*产品等级*/,
         SDD.nQty AS nOrderQty,
         SUM(D.nOutLengthM) AS nOutLengthM,
         SUM(CASE i.sUnit WHEN N'M' THEN D.nOutLengthM - ISNULL(D.nFreeQty, 0) WHEN N'YD' THEN D.nOutLengthYD ELSE D.nOutWeight - ISNULL(D.nFreeQty, 0) END) AS nOutQty,
         SUM(ISNULL(D.nFreeQty, 0)) AS nFreeQty,
         Sum(1) AS nOutPieceQty,
         D.nACPrice,
         sdd.nPrice AS nOrderPrice,
         SUM(CASE i.sUnit WHEN N'M' THEN D.nOutLengthM - ISNULL(D.nFreeQty, 0) WHEN N'YD' THEN D.nOutLengthYD ELSE D.nOutWeight - ISNULL(D.nFreeQty, 0) END) * D.nACPrice AS dtlAmount,
         CONVERT (DECIMAL (9, 2), 0) AS dtlAmount1,
         D.nExchangeRate,
         D.sCurrency,
         PG.sSalesGroupName,
         PS.sSalesName,
         H.tStoreOutTime,
         P.sMaterialTypeName AS TypeName,
         D.usdOrderDtlGUID,
         SDD.sRemark AS OrderDtlRemark,
         H.uGUID AS ummOutHdrGUID,
         SDD.nCutLooseCost,
         CASE WHEN isnull(C.bMonthly, 0) = 0 THEN '现结' ELSE '月结' + CONVERT (NVARCHAR (10), C.iReceivableDays) + '天' END AS '结算方式',
         CM.sCompanyName,
         ISNULL(F.dPromotionDate, '') AS dPromotionDate,
         F.sTatisticsNo AS Series,
         F.sProductType AS 产品类别,
         C.sBusinessType,
         H.upbCustomerGUID,
         c.tCreateTime AS tCustCreateTime
INTO     #Sales
FROM     dbo.mmOutHdr AS H WITH (NOLOCK)
         INNER JOIN
         dbo.mmStoreOutType AS O WITH (NOLOCK)
         ON H.ummStoreOutTypeGUID = O.uGUID
         INNER JOIN
         dbo.mmOutDtl AS D WITH (NOLOCK)
         ON H.uGUID = D.ummOutHdrGUID
         INNER JOIN
         dbo.mmInDtl AS I WITH (NOLOCK)
         ON D.ummInDtlGUID = I.uGUID
         INNER JOIN
         dbo.mmInHdr AS E WITH (NOLOCK)
         ON I.ummInHdrGUID = E.uGUID
         INNER JOIN
         dbo.mmMaterialFabricSample AS F WITH (NOLOCK)
         ON I.sSampleMaterialNo = F.sMaterialNo
         INNER JOIN
         mmMaterial AS Q WITH (NOLOCK)
         ON I.sSampleMaterialNo = Q.sMaterialNo
         LEFT OUTER JOIN
         dbo.mmMaterialType AS P WITH (NOLOCK)
         ON Q.ummMaterialTypeGUID = P.uGUID
         LEFT OUTER JOIN
         dbo.mmMaterialType AS R
         ON R.uGUID = P.ummMaterialTypeGUID
         LEFT OUTER JOIN
         dbo.pbCustomer AS C WITH (NOLOCK)
         ON H.upbCustomerGUID = C.uGUID
         LEFT OUTER JOIN
         smLocalCompany AS CM WITH (NOLOCK)
         ON CM.iCompanyID = C.iCompanyID
         LEFT OUTER JOIN
         dbo.pbSales AS PS WITH (NOLOCK)
         ON PS.uGUID = C.upbSalesGUID
         LEFT OUTER JOIN
         dbo.pbSalesGroup AS PG WITH (NOLOCK)
         ON PG.uGUID = PS.upbSalesGroupGUID
         LEFT OUTER JOIN
         dbo.sdOrderDtl AS SDD WITH (NOLOCK)
         ON SDD.uGUID = D.usdOrderDtlGUID
         LEFT OUTER JOIN
         dbo.sdOrderHdr AS SD WITH (NOLOCK)
         ON SD.uGUID = SDD.usdOrderHdrGUID
         LEFT OUTER JOIN
         dbo.pbSales AS SSD WITH (NOLOCK)
         ON SSD.uGUID = SD.upbSalesGUID
         LEFT OUTER JOIN
         dbo.pbCurrency AS PCY WITH (NOLOCK)
         ON PCY.sCurrency = D.sCurrency
         LEFT OUTER JOIN
         dbo.sdOrderType AS T WITH (NOLOCK)
         ON SD.sOrderType = T.sOrderType
WHERE    O.[sStoreOutType] IN ('销售发货', '店铺销售', '快销销售')
         AND H.sStoreOutStatus = 'CFM'
         AND H.tConfirmTime >= '2024-01-01'
         AND H.tConfirmTime < '2025-1-1'
--AND PG.sSalesGroupName IN ('深圳营业部','东莞营业部')
-- AND I.sSampleMaterialNo like N'%GAM%')) 
--And (PG.iCompanyID= 1 OR 1&C.iCompanyID >1  OR dbo.fnpbIsHeadCompany( 1) = 1)
GROUP BY H.sStoreOutNo, D.sOrderNo, C.sCustomerName, O.[sStoreOutType], ISNULL(H.iTotalPackage, 0), ISNULL(H.nFreight, 0), ISNULL(H.nOtherCost, 0), ISNULL(H.nBatchCost, 0), ISNULL(H.nAmount, 0), D.nACPrice, PG.sSalesGroupName, PS.sSalesName, SSD.sSalesName, H.tStoreOutTime, I.sSampleMaterialNo, ISNULL(F.dPromotionDate, ''), P.sMaterialTypeName, H.tCreateTime, H.uGUID, Q.nStdPrice, SDD.nCutLooseCost, SDD.sRemark, sdd.nPrice, D.sCurrency, C.sBusinessType, D.nExchangeRate, C.bMonthly, C.iReceivableDays, CM.sCompanyName, D.usdOrderDtlGUID, F.sSellingState, SDD.nQty, T.sOrderTypeName, F.sProductBitType, F.dPromotionDate, F.sTatisticsNo, F.sProductType, H.upbCustomerGUID, c.tCreateTime, H.tConfirmTime;

UPDATE #Sales
SET    dtlAmount1 = nOutQty * nACPrice
WHERE  sCurrency = 'RMB';

UPDATE #Sales
SET    dtlAmount1 = H.nOutQty * (CASE WHEN bExchangeMode = 1 THEN H.nACPrice / NULLIF (ISNULL(CASE WHEN PCY.nExchangeRate = 0 THEN PC.nExchangeRate ELSE PCY.nExchangeRate END, PC.nExchangeRate), 0) ELSE H.nACPrice * ISNULL(CASE WHEN PCY.nExchangeRate = 0 THEN PC.nExchangeRate ELSE PCY.nExchangeRate END, PC.nExchangeRate) END)
FROM   #Sales AS h
       INNER JOIN
       (SELECT   H.nExchangeRate,
                 D.ummOutHdrGUID,
                 D.usdOrderDtlGUID
        FROM     dbo.fiReceivableHdr AS H WITH (NOLOCK)
                 INNER JOIN
                 dbo.fiReceivableDtl AS D WITH (NOLOCK)
                 ON D.ufiReceivableHdrGUID = H.uGUID
                 INNER JOIN
                 #Sales AS E
                 ON D.ummOutHdrGUID = E.ummOutHdrGUID
        --WHERE D.ummOutHdrGUID IN (SELECT ummOutHdrGUID FROM #Sales)
        GROUP BY H.nExchangeRate, D.ummOutHdrGUID, D.usdOrderDtlGUID) AS PCY
       ON PCY.ummOutHdrGUID = h.ummOutHdrGUID
          AND PCY.usdOrderDtlGUID = h.usdOrderDtlGUID
       INNER JOIN
       dbo.pbCurrency AS PC
       ON H.sCurrency = PC.sCurrency
WHERE  H.sCurrency <> 'RMB';

--/*产品等级*/
--SELECT A.*
--INTO #PartSellerGrade
--FROM [ZhidaLog].[dbo].[Zhida_PartSellerGrade] A
--JOIN (
--	SELECT sMaterialNo,MAX(dShipdate) dShipdate
--	FROM [ZhidaLog].[dbo].[Zhida_PartSellerGrade]
--	GROUP BY sMaterialNo
--	) B ON A.sMaterialNo = B.sMaterialNo AND A.dShipdate = B.dShipdate 
--update A
--set sProductGrade=iif(isnull(b.sProductGrade,'')<>'',b.sProductGrade,a.sSellingState1)
--from #Sales a
--left join #PartSellerGrade b on A.sSampleMaterialNo = B.sMaterialNo
--/*客户级别*/
--SELECT A.*
--INTO #CustGrade
--FROM [ZhidaLog].[dbo].[Zhida_CustomerGrade] A
--JOIN (
--	SELECT upbCustomerGUID,MAX(dShipdate) dShipdate
--	FROM [ZhidaLog].[dbo].[Zhida_CustomerGrade]
--	GROUP BY upbCustomerGUID
--	) B ON A.upbCustomerGUID = B.upbCustomerGUID AND A.dShipdate = B.dShipdate 
--update A
--set 客户级别=iif(b.sCustGrade is null,iif(cast(tCustCreateTime as date)>=cast(dateadd(day,-90,getdate()) as date),'新客','万级下') ,b.sCustGrade)  
--	,近1年销售金额=isnull(b.nShipAmt,0)
--from #Sales a
--left join #CustGrade b on A.upbCustomerGUID = B.upbCustomerGUID
--SELECT DISTINCT sCustomerName 
--INTO #Sales1
--FROM #Sales
--WHERE CAST(tConfirmTime AS DATE) BETWEEN '2024-8-1' AND '2024-12-31'
SELECT *
FROM   #Sales;

DROP TABLE #Sales;


--DROP table #CustGrade
--DROP table #PartSellerGrade
--DROP table #Sales1