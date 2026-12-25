DECLARE @partnum AS NVARCHAR (50) = N'LAURA-68';

SELECT A.uGUID,
       A.sDistributionNo,
       A.usdOrderDtlGUID,
       A.sOrderNo,
       F.sOrderTypeName,
       A.sSampleMaterialNo,
       A.nQty,
       A.ummPurchaseContractDtlGUID,
       B.bSameMaterialLot,
       A.sContractNo,
       A.dFirstPromiseDate,
       A.dPromiseDate,
       A.dOriginalPromiseDate,
       A.nRemainQty,
       A.sCreator,
       A.tCreateTime,
       A.sUpdateMan,
       A.tUpdateTime,
       A.bNotUpdatePromiseDate,
       B.bSpecialOrder,
       B.sRemark AS N'订单明细备注',
       C.dReleaseDate AS N'销售订单时间',
       D.sCustomerName,
       B.nQty AS N'销售订单量',
       E.sSellingState,
       B.dDeliveryDate,
       a.bReplenishment AS [是否补货],
       a.nReplenishmentQty AS [补货数量],
       B.bQuasiMeter AS N'准米数',
       A.sRemark AS N'分货备注',
       B.sArea AS N'下达仓库',
       B.sStatus AS N'订单明细状态',
       CONVERT (NVARCHAR (200), NULL) AS N'被借订单号',
       CONVERT (DATETIME, NULL) AS tFirstAuditTime,
       B.dShippingDate,
       B.bDeliverImmediately AS N'是否货到即发',
       ISNULL(A.bIsDeliveried, 0) AS N'是否分货完成',
       G.sUserName AS N'订单创建人',
       ISNULL(A.bShipmentPlanInform, 0) AS N'是否等通知发货'
INTO   #tmpDistribution
FROM   dbo.sdOrderDistribution AS A WITH (NOLOCK)
       INNER JOIN
       dbo.sdOrderDtl AS B WITH (NOLOCK)
       ON B.uGUID = A.usdOrderDtlGUID
       INNER JOIN
       dbo.sdOrderHdr AS C WITH (NOLOCK)
       ON C.uGUID = B.usdOrderHdrGUID
       LEFT OUTER JOIN
       dbo.pbCustomer AS D WITH (NOLOCK)
       ON D.uGUID = C.upbCustomerGUID
       LEFT OUTER JOIN
       mmMaterialFabricSample AS E WITH (NOLOCK)
       ON E.sMaterialNo = B.sSampleMaterialNo
       INNER JOIN
       dbo.sdOrderType AS F WITH (NOLOCK)
       ON F.sOrderType = C.sOrderType
       LEFT OUTER JOIN
       dbo.smUser AS G WITH (NOLOCK)
       ON G.sUserID = C.sCreator
       INNER JOIN
       mmPurchaseContractDtl AS P WITH (NOLOCK)
       ON P.uGUID = A.ummPurchaseContractDtlGUID
       INNER JOIN
       pbContractHdr AS Q WITH (NOLOCK)
       ON Q.uGUID = P.upbContractHdrGUID
WHERE  C.sOrderType <> N'C'
       --AND A.sSampleMaterialNo='ADDA-40'
       AND A.sSampleMaterialNo = @partnum
       --AND B.sStatus=N'正常'
       --AND C.sStatus=N'订单已审核'
       AND P.sStatus <> N'完成'
       AND Q.sStatus <> N'采购完成';

UPDATE #tmpDistribution
SET    [被借订单号] = B.sOrderNo
FROM   #tmpDistribution AS A
       INNER JOIN
       (SELECT   B1.usdOrderDtlGUID,
                 dbo.fnpbConcatStringDistinct(A1.sOrderNo) AS sOrderNo
        FROM     dbo.mmBorrowDtl AS A1 WITH (NOLOCK)
                 INNER JOIN
                 dbo.mmBorrowHdr AS B1 WITH (NOLOCK)
                 ON B1.uGUID = A1.ummBorrowHdrGUID
        WHERE    EXISTS (SELECT TOP 1 1
                         FROM   #tmpDistribution AS C1
                         WHERE  C1.usdOrderDtlGUID = B1.usdOrderDtlGUID)
                 AND B1.tAuditTime IS NOT NULL
        GROUP BY B1.usdOrderDtlGUID) AS B
       ON B.usdOrderDtlGUID = A.usdOrderDtlGUID;

UPDATE #tmpDistribution
SET    [是否分货完成] = 1
FROM   #tmpDistribution AS A
WHERE  A.nRemainQty = 0;

SELECT *
FROM   #tmpDistribution;

DROP TABLE #tmpDistribution;