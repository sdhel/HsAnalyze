SET NOCOUNT ON
/*库存数, 库存有效量, 采购剩余量,采购订单分货剩余量，都是实时数据*/
/*============================================================
  1. 销售出货日明细（唯一一次扫描 mmOutHdr/mmOutDtl/mmInDtl）
     先按 物料+日期 聚合，再从其中取 TOP20 物料
============================================================*/; --前20销售量 物料数据分析 需要字段 日期, 出货数量 , 入库数量, 库存数, 库存有效量, 

--采购销售订单,采购销售订单剔除计划用户,库存销售订单量, 销售订单借货量 ,采购下单量, 采购剩余量,采购订单分货剩余量
DECLARE @partnum AS NVARCHAR (50) = N'LAURA-68';

WITH   ShipDaily
AS     (SELECT   I.sSampleMaterialNo,
                 CAST (H.tConfirmTime AS DATE) AS dShipDate,
                 SUM(CASE I.sUnit WHEN N'M' THEN D.nOutLengthM - ISNULL(D.nFreeQty, 0) WHEN N'YD' THEN D.nOutLengthYD ELSE D.nOutWeight - ISNULL(D.nFreeQty, 0) END) AS nShiptQty
        FROM     dbo.mmOutHdr AS H WITH (NOLOCK)
                 INNER JOIN
                 dbo.mmOutDtl AS D WITH (NOLOCK)
                 ON H.uGUID = D.ummOutHdrGUID
                 INNER JOIN
                 dbo.mmInDtl AS I WITH (NOLOCK)
                 ON D.ummInDtlGUID = I.uGUID
                 INNER JOIN
                 dbo.mmStoreOutType AS O WITH (NOLOCK)
                 ON H.ummStoreOutTypeGUID = O.uGUID
        WHERE    O.sStoreOutType IN ('销售发货', '店铺销售', '快销销售')
                 AND H.tConfirmTime >= '2026-01-01'
        GROUP BY I.sSampleMaterialNo, CAST (H.tConfirmTime AS DATE)),
       Top20
AS     (SELECT   TOP (20) sSampleMaterialNo,
                          SUM(nShiptQty) AS nShiptQty,
                          RANK() OVER (ORDER BY SUM(nShiptQty) DESC) AS nRank
        FROM     ShipDaily
        WHERE    sSampleMaterialNo = @partnum
        GROUP BY sSampleMaterialNo
        ORDER BY SUM(nShiptQty) DESC, sSampleMaterialNo)
SELECT sSampleMaterialNo,
       nShiptQty,
       nRank
INTO   #SHIP1
FROM   Top20;

CREATE UNIQUE CLUSTERED INDEX PK_SHIP1
    ON #SHIP1(sSampleMaterialNo)
/*============================================================
  2. 销售出货量（日维度，仅保留 TOP20 物料）
     复用 ShipDaily，不重复扫描大表
============================================================*/;

WITH   ShipDaily
AS     (SELECT   I.sSampleMaterialNo,
                 CAST (H.tConfirmTime AS DATE) AS dShipDate,
                 SUM(CASE I.sUnit WHEN N'M' THEN D.nOutLengthM - ISNULL(D.nFreeQty, 0) WHEN N'YD' THEN D.nOutLengthYD ELSE D.nOutWeight - ISNULL(D.nFreeQty, 0) END) AS nShiptQty
        FROM     dbo.mmOutHdr AS H WITH (NOLOCK)
                 INNER JOIN
                 dbo.mmOutDtl AS D WITH (NOLOCK)
                 ON H.uGUID = D.ummOutHdrGUID
                 INNER JOIN
                 dbo.mmInDtl AS I WITH (NOLOCK)
                 ON D.ummInDtlGUID = I.uGUID
                 INNER JOIN
                 dbo.mmStoreOutType AS O WITH (NOLOCK)
                 ON H.ummStoreOutTypeGUID = O.uGUID
        WHERE    O.sStoreOutType IN ('销售发货', '店铺销售', '快销销售')
                 AND H.tConfirmTime >= '2026-01-01'
        GROUP BY I.sSampleMaterialNo, CAST (H.tConfirmTime AS DATE))
SELECT SD.sSampleMaterialNo,
       SD.dShipDate,
       SD.nShiptQty
INTO   #SHIP
FROM   ShipDaily AS SD
       INNER JOIN
       #SHIP1 AS S
       ON S.sSampleMaterialNo = SD.sSampleMaterialNo;

CREATE UNIQUE CLUSTERED INDEX PK_SHIP
    ON #SHIP(sSampleMaterialNo, dShipDate);

/*============================================================
  3. 入库数量
============================================================*/
SELECT   B.sSampleMaterialNo,
         CAST (A.tStoreInTime AS DATE) AS dInDate,
         SUM(CASE B.sUnit WHEN N'M' THEN B.nInLengthM WHEN N'YD' THEN B.nInLengthYD ELSE B.nInWeight END) AS nInQty
INTO     #IN
FROM     dbo.mmInHdr AS A WITH (NOLOCK)
         INNER JOIN
         dbo.mmInDtl AS B WITH (NOLOCK)
         ON B.ummInHdrGUID = A.uGUID
         INNER JOIN
         dbo.mmStoreInType AS C WITH (NOLOCK)
         ON C.uGUID = A.ummStoreInTypeGUID
         INNER JOIN
         #SHIP1 AS S
         ON S.sSampleMaterialNo = B.sSampleMaterialNo
WHERE    A.sStoreInStatus = 'CFM'
         AND A.tStoreInTime >= '2026-01-01'
         AND C.sStoreInType IN ('采购入库', '免检入库', '检验入库')
GROUP BY B.sSampleMaterialNo, CAST (A.tStoreInTime AS DATE);

CREATE UNIQUE CLUSTERED INDEX PK_IN
    ON #IN(sSampleMaterialNo, dInDate);

/*============================================================
  4. 采购合同下单量
============================================================*/
SELECT   B.sSampleMaterialNo,
         CAST (A.tAuditTime AS DATE) AS dPODate,
         SUM(B.nQty) AS nPOQty
INTO     #PO
FROM     dbo.pbContractHdr AS A WITH (NOLOCK)
         INNER JOIN
         dbo.mmPurchaseContractDtl AS B WITH (NOLOCK)
         ON A.uGUID = B.upbContractHdrGUID
         INNER JOIN
         #SHIP1 AS S
         ON S.sSampleMaterialNo = B.sSampleMaterialNo
WHERE    A.bUsable = 1
         AND A.sContractType IN ('成品布采购合同', '成品布外加工合同')
         AND A.sStatus = N'采购已审核'
         AND A.tAuditTime >= '2026-01-01'
GROUP BY B.sSampleMaterialNo, CAST (A.tAuditTime AS DATE);

CREATE UNIQUE CLUSTERED INDEX PK_PO
    ON #PO(sSampleMaterialNo, dPODate);

/*============================================================
  5. 销售订单量（采购销售 / 库存销售 / 剔除广东采购计划）
============================================================*/
SELECT   B.sSampleMaterialNo,
         CAST (A.dAuditDate AS DATE) AS dOrderDate,
         SUM(CASE WHEN A.sOrderType = 'A' THEN B.nQty ELSE 0 END) AS nPOQty /*采购销售订单量*/,
         SUM(CASE WHEN A.sOrderType = 'B' THEN B.nQty ELSE 0 END) AS nStockQty /*库存销售订单量*/,
         SUM(CASE WHEN D.sCustomerName LIKE '%广东采购计划%' THEN 0 ELSE B.nQty END) AS nGDQty /*剔除计划用户*/
INTO     #SO
FROM     dbo.sdOrderHdr AS A WITH (NOLOCK)
         INNER JOIN
         dbo.sdOrderDtl AS B WITH (NOLOCK)
         ON B.usdOrderHdrGUID = A.uGUID
            AND B.bUsable = 1
         LEFT OUTER JOIN
         dbo.pbCustomer AS D WITH (NOLOCK)
         ON D.uGUID = A.upbCustomerGUID
         INNER JOIN
         #SHIP1 AS S
         ON S.sSampleMaterialNo = B.sSampleMaterialNo
WHERE    A.bUsable = 1
         AND A.dAuditDate >= '2026-01-01'
         AND A.sOrderType IN ('A', 'B')
GROUP BY B.sSampleMaterialNo, CAST (A.dAuditDate AS DATE);

CREATE UNIQUE CLUSTERED INDEX PK_SO
    ON #SO(sSampleMaterialNo, dOrderDate);

/*============================================================
  6. 销售订单借货量
============================================================*/
SELECT   B.sSampleMaterialNo,
         CAST (A.tConfirmTime AS DATE) AS dBorrowDate,
         SUM(B.nBorrowQty) AS nBorrowQty
INTO     #Borrow
FROM     dbo.mmBorrowHdr AS A WITH (NOLOCK)
         INNER JOIN
         dbo.mmBorrowDtl AS B WITH (NOLOCK)
         ON B.ummBorrowHdrGUID = A.uGUID
         INNER JOIN
         #SHIP1 AS S
         ON S.sSampleMaterialNo = B.sSampleMaterialNo
WHERE    A.tConfirmTime >= '2026-01-01'
GROUP BY B.sSampleMaterialNo, CAST (A.tConfirmTime AS DATE);

CREATE UNIQUE CLUSTERED INDEX PK_Borrow
    ON #Borrow(sSampleMaterialNo, dBorrowDate);

/*============================================================
  7. PartTran库存
============================================================*/
SELECT   sSampleMaterialNo,
         TranDate,
         SUM([期末库存]) AS [期末库存],
         SUM([期末库存额]) AS [期末库存额],
         SUM([可用库存]) AS [可用库存],
         SUM([采购下单量]) AS [采购下单量],
         SUM([采购剩余量]) AS [采购剩余量],
         SUM([采购分货剩余量]) AS [采购分货剩余量],
         SUM([采购销售订单量]) AS [采购销售订单量],
         SUM([库存销售订单量]) AS [库存销售订单量],
         SUM([销售订单借货量]) AS [销售订单借货量],
         SUM([采购销售订单剔除计划用户量]) AS [采购销售订单剔除计划用户量]
INTO     #PT
FROM     [192.168.8.100].[TextileLog].[dbo].[PartTran] AS A
WHERE    A.sSampleMaterialNo IN (SELECT DISTINCT sSampleMaterialNo
                                 FROM   #SHIP1)
GROUP BY sSampleMaterialNo, TranDate;

CREATE UNIQUE CLUSTERED INDEX PK_PT
    ON #PT(sSampleMaterialNo, TranDate)
/*============================================================
  8. 合并输出（Keys UNION + LEFT JOIN Agg + LEFT JOIN #PT）
============================================================*/;

WITH     Keys
AS       (SELECT sSampleMaterialNo,
                 dShipDate AS dTranDate
          FROM   #SHIP
          UNION
          SELECT sSampleMaterialNo,
                 dInDate
          FROM   #IN
          UNION
          SELECT sSampleMaterialNo,
                 dPODate
          FROM   #PO
          UNION
          SELECT sSampleMaterialNo,
                 dOrderDate
          FROM   #SO
          UNION
          SELECT sSampleMaterialNo,
                 dBorrowDate
          FROM   #Borrow
          UNION
          SELECT sSampleMaterialNo,
                 TranDate
          FROM   #PT),
         Agg
AS       (SELECT sSampleMaterialNo,
                 dShipDate AS dTranDate,
                 'SHIP' AS Metric,
                 nShiptQty AS v
          FROM   #SHIP
          UNION ALL
          SELECT sSampleMaterialNo,
                 dInDate,
                 'IN',
                 nInQty
          FROM   #IN
          UNION ALL
          SELECT sSampleMaterialNo,
                 dPODate,
                 'PO',
                 nPOQty
          FROM   #PO
          UNION ALL
          SELECT sSampleMaterialNo,
                 dOrderDate,
                 'ORDPO',
                 nPOQty
          FROM   #SO
          UNION ALL
          SELECT sSampleMaterialNo,
                 dOrderDate,
                 'STOCK',
                 nStockQty
          FROM   #SO
          UNION ALL
          SELECT sSampleMaterialNo,
                 dOrderDate,
                 'GD',
                 nGDQty
          FROM   #SO
          UNION ALL
          SELECT sSampleMaterialNo,
                 dBorrowDate,
                 'BORROW',
                 nBorrowQty
          FROM   #Borrow)
SELECT   K.sSampleMaterialNo AS 料号,
         S.nRank AS 排名,
         K.dTranDate AS 交易日期,
         ISNULL(SUM(CASE WHEN A.Metric = 'SHIP' THEN A.v END), 0) AS 出货数量,
         ISNULL(SUM(CASE WHEN A.Metric = 'IN' THEN A.v END), 0) AS 入库数量,
         ISNULL(SUM(CASE WHEN A.Metric = 'PO' THEN A.v END), 0) AS 采购单下单量,
         ISNULL(SUM(CASE WHEN A.Metric = 'ORDPO' THEN A.v END), 0) AS 采购销售订,
         ISNULL(SUM(CASE WHEN A.Metric = 'STOCK' THEN A.v END), 0) AS 库存量,
         ISNULL(SUM(CASE WHEN A.Metric = 'GD' THEN A.v END), 0) AS 广东计划订单,
         ISNULL(SUM(CASE WHEN A.Metric = 'BORROW' THEN A.v END), 0) AS 当天借货量,
         ISNULL(MAX(P.[期末库存]), 0) AS [库存数],
         ISNULL(MAX(P.[可用库存]), 0) AS [库存有效量],
         ISNULL(MAX(P.[期末库存额]), 0) AS [期末库存额],
         ISNULL(MAX(P.[采购下单量]), 0) AS [采购下单量],
         ISNULL(MAX(P.[采购剩余量]), 0) AS [采购剩余量],
         ISNULL(MAX(P.[采购分货剩余量]), 0) AS [采购分货剩余量],
         ISNULL(MAX(P.[采购销售订单量]), 0) AS [采购销售订单量],
         ISNULL(MAX(P.[库存销售订单量]), 0) AS [库存销售订单量],
         ISNULL(MAX(P.[销售订单借货量]), 0) AS [销售订单借货量],
         ISNULL(MAX(P.[采购销售订单剔除计划用户量]), 0) AS [采购销售订单剔除计划用户量]
FROM     Keys AS K
         INNER JOIN
         #SHIP1 AS S
         ON S.sSampleMaterialNo = K.sSampleMaterialNo
         LEFT OUTER JOIN
         Agg AS A
         ON A.sSampleMaterialNo = K.sSampleMaterialNo
            AND A.dTranDate = K.dTranDate
         LEFT OUTER JOIN
         #PT AS P
         ON P.sSampleMaterialNo = K.sSampleMaterialNo
            AND P.TranDate = K.dTranDate
GROUP BY K.sSampleMaterialNo, S.nRank, K.dTranDate
ORDER BY K.dTranDate, K.sSampleMaterialNo;

/*============================================================
  9. 清理
============================================================*/
DROP TABLE #SHIP1, #SHIP, #IN, #PO, #SO, #Borrow, #PT;