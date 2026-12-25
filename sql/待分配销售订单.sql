DECLARE @partnum AS NVARCHAR (50) = N'LAURA-68';

SELECT   A.uGUID,
         A.sSampleMaterialNo,
         G.sSellingState,
         NULL AS N'分配状态',
         B.sOrderNo,
         A.iOrderNo AS N'订单序号',
         B.dReceivedDate AS N'下单时间',
         B.dAuditDate AS N'订单审核时间',
         C.sCustomerName,
         D.sCompanyName,
         E.sSalesName,
         F.sOrderTypeName AS N'订单类型',
         A.bQuasiMeter AS N'准米数',
         A.bSameMaterialLot AS N'同批次',
         A.bRushOrder AS N'急单',
         ISNULL(A.bDeliverImmediately, 0) AS N'货到即发',
         B.sTradeMode AS N'交货方式',
         B.sStatus AS N'订单状态',
         A.nQty AS N'下单量',
         A.nRemainQty AS N'待采购量',
         A.sRemark AS N'订单明细备注',
         A.sArea,
         B.dReceivedDate,
         CONVERT (BIT, 1) AS bNotReturn, --需要还货
         A.sUnit
INTO     #temp
FROM     dbo.sdOrderDtl AS A WITH (NOLOCK)
         INNER JOIN
         dbo.sdOrderHdr AS B WITH (NOLOCK)
         ON B.uGUID = A.usdOrderHdrGUID
         INNER JOIN
         dbo.pbCustomer AS C WITH (NOLOCK)
         ON C.uGUID = B.upbCustomerGUID
         INNER JOIN
         dbo.smLocalCompany AS D WITH (NOLOCK)
         ON D.iCompanyID = B.iCompanyID
         INNER JOIN
         dbo.pbSales AS E WITH (NOLOCK)
         ON E.uGUID = B.upbSalesGUID
         INNER JOIN
         dbo.sdOrderType AS F WITH (NOLOCK)
         ON F.sOrderType = B.sOrderType
         INNER JOIN
         dbo.mmMaterialFabricSample AS G WITH (NOLOCK)
         ON G.sMaterialNo = a.sSampleMaterialNo
WHERE    A.bUsable = 1
         AND B.bUsable = 1
         AND A.nRemainQty > 0
         AND F.sOrderTypeName <> N'库存预留'
         AND B.sOrderType IN ('A')
         AND A.sStatus <> N'出货完成'
         AND B.sAuditMan IS NOT NULL
         AND A.sIsDeliveried = N'N'
         AND ISNULL(A.bNotDistribution, 0) = 0
         AND A.sSampleMaterialNo = @partnum
ORDER BY B.dReceivedDate, B.sOrderNo, A.sSampleMaterialNo;

UPDATE #temp
SET    bNotReturn = 0
FROM   #temp AS A
WHERE  A.待采购量 = 0
       AND EXISTS (SELECT TOP 1 1
                   FROM   dbo.mmBorrowDtl AS B WITH (NOLOCK)
                          INNER JOIN
                          dbo.mmBorrowHdr AS C WITH (NOLOCK)
                          ON C.uGUID = B.ummBorrowHdrGUID
                   WHERE  B.usdOrderDtlGUID = A.uGUID
                          AND ISNULL(C.bNeedReturn, 0) = 0);

SELECT *
FROM   #temp
WHERE  bNotReturn = 1;

DROP TABLE #temp;