SET NOCOUNT ON;

SET ANSI_WARNINGS OFF;

DECLARE @partnum AS NVARCHAR (50) = N'LAURA-68';

SELECT   H.tConfirmTime,
         H.sStoreOutNo,
         O.[sStoreOutType],
         D.sOrderNo,
         T.sOrderTypeName,
         C.sCustomerName,
         CONVERT (NVARCHAR (20), '') AS sCustGrade,
         I.sSampleMaterialNo,
         F.sProductBitType,
         F.sSellingState AS sSellingState1,
         CONVERT (NVARCHAR (20), '') AS sProductGrade /*产品等级*/,
         SDD.nQty AS nOrderQty,
         SUM(D.nOutLengthM) AS nOutLengthM,
         SUM(CASE i.sUnit WHEN N'M' THEN D.nOutLengthM - ISNULL(D.nFreeQty, 0) WHEN N'YD' THEN D.nOutLengthYD ELSE D.nOutWeight - ISNULL(D.nFreeQty, 0) END) AS nOutQty,
         SUM(ISNULL(D.nFreeQty, 0)) AS nFreeQty,
         Sum(1) AS nOutPieceQty,
         D.nACPrice,
         sdd.nPrice AS nOrderPrice,
         SUM(CASE i.sUnit WHEN N'M' THEN D.nOutLengthM - ISNULL(D.nFreeQty, 0) WHEN N'YD' THEN D.nOutLengthYD ELSE D.nOutWeight - ISNULL(D.nFreeQty, 0) END) * D.nACPrice AS dtlAmount,
         CONVERT (DECIMAL (9, 2), 0) AS dtlAmount1,
         CONVERT (DECIMAL (18, 5), 0) AS nExchangeRate,
         D.sCurrency,
         PG.sSalesGroupName,
         PS.sSalesName,
         H.tStoreOutTime,
         P.sMaterialTypeName AS TypeName,
         D.usdOrderDtlGUID,
         SDD.sRemark AS OrderDtlRemark,
         H.uGUID AS ummOutHdrGUID,
         SDD.nCutLooseCost,
         CM.sCompanyName,
         ISNULL(F.dPromotionDate, '') AS dPromotionDate,
         F.sTatisticsNo AS Series,
         F.sProductType AS 产品类别,
         C.sBusinessType,
         H.upbCustomerGUID,
         c.tCreateTime AS tCustCreateTime,
         SDD.sOnetimeorder /*一次性订单*/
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
         AND CAST (H.tConfirmTime AS DATE) >= CAST (dateadd(month, -3, getdate()) AS DATE)
         AND I.sSampleMaterialNo = @partnum
GROUP BY H.sStoreOutNo, D.sOrderNo, C.sCustomerName, O.[sStoreOutType], ISNULL(H.iTotalPackage, 0), ISNULL(H.nFreight, 0), ISNULL(H.nOtherCost, 0), ISNULL(H.nBatchCost, 0), ISNULL(H.nAmount, 0), D.nACPrice, PG.sSalesGroupName, PS.sSalesName, SSD.sSalesName, H.tStoreOutTime, I.sSampleMaterialNo, ISNULL(F.dPromotionDate, ''), P.sMaterialTypeName, H.tCreateTime, H.uGUID, Q.nStdPrice, SDD.nCutLooseCost, SDD.sRemark, sdd.nPrice, D.sCurrency, C.sBusinessType, C.bMonthly, C.iReceivableDays, CM.sCompanyName, D.usdOrderDtlGUID, F.sSellingState, SDD.nQty, T.sOrderTypeName, F.sProductBitType, F.dPromotionDate, F.sTatisticsNo, F.sProductType, H.upbCustomerGUID, c.tCreateTime, H.tConfirmTime, SDD.sOnetimeorder;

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
        WHERE    D.ummOutHdrGUID IN (SELECT ummOutHdrGUID
                                     FROM   #Sales)
        GROUP BY H.nExchangeRate, D.ummOutHdrGUID, D.usdOrderDtlGUID) AS PCY
       ON PCY.ummOutHdrGUID = h.ummOutHdrGUID
          AND PCY.usdOrderDtlGUID = h.usdOrderDtlGUID
       INNER JOIN
       dbo.pbCurrency AS PC
       ON H.sCurrency = PC.sCurrency
WHERE  H.sCurrency <> 'RMB';

/*产品等级*/
SELECT A.*
INTO   #PartSellerGrade
FROM   [ZhidaLog].[dbo].[Zhida_PartSellerGrade] AS A
       INNER JOIN
       (SELECT   sMaterialNo,
                 MAX(dShipdate) AS dShipdate
        FROM     [ZhidaLog].[dbo].[Zhida_PartSellerGrade]
        GROUP BY sMaterialNo) AS B
       ON A.sMaterialNo = B.sMaterialNo
          AND A.dShipdate = B.dShipdate;

UPDATE A
SET    sProductGrade = IIF (isnull(b.sProductGrade, '') <> '', b.sProductGrade, a.sSellingState1)
FROM   #Sales AS a
       LEFT OUTER JOIN
       #PartSellerGrade AS b
       ON A.sSampleMaterialNo = B.sMaterialNo;

/*sCustGrade*/
SELECT A.*
INTO   #CustGrade
FROM   [ZhidaLog].[dbo].[Zhida_CustomerGrade] AS A
       INNER JOIN
       (SELECT   upbCustomerGUID,
                 MAX(dShipdate) AS dShipdate
        FROM     [ZhidaLog].[dbo].[Zhida_CustomerGrade]
        GROUP BY upbCustomerGUID) AS B
       ON A.upbCustomerGUID = B.upbCustomerGUID
          AND A.dShipdate = B.dShipdate;

UPDATE A
SET    sCustGrade = IIF (b.sCustGrade IS NULL, IIF (CAST (tCustCreateTime AS DATE) >= CAST (dateadd(day, -90, getdate()) AS DATE), '新客', '万级下'), b.sCustGrade)
FROM   #Sales AS a
       LEFT OUTER JOIN
       #CustGrade AS b
       ON A.upbCustomerGUID = B.upbCustomerGUID;

SELECT *
FROM   #Sales;

DROP TABLE #Sales;

DROP TABLE #CustGrade;

DROP TABLE #PartSellerGrade;