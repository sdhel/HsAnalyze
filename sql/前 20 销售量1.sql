SET NOCOUNT ON;

/*========== 1. 前20销售量（物料维度） ==========*/
SELECT TOP 20
    I.sSampleMaterialNo,
    SUM(CASE I.sUnit 
            WHEN N'M'  THEN D.nOutLengthM  - ISNULL(D.nFreeQty,0)
            WHEN N'YD' THEN D.nOutLengthYD
            ELSE D.nOutWeight - ISNULL(D.nFreeQty,0)
        END) AS nShiptQty
INTO #SHIP1
FROM dbo.mmOutHdr H 
INNER JOIN dbo.mmOutDtl AS D WITH(NOLOCK) ON H.uGUID = D.ummOutHdrGUID 
INNER JOIN dbo.mmInDtl  I WITH(NOLOCK) ON D.ummInDtlGUID = I.uGUID
INNER JOIN dbo.mmStoreOutType AS O WITH(NOLOCK) ON H.ummStoreOutTypeGUID = O.uGUID
WHERE O.sStoreOutType IN ('销售发货','店铺销售','快销销售')
  AND H.tConfirmTime >= '2026-01-01'
GROUP BY I.sSampleMaterialNo
ORDER BY nShiptQty DESC;

CREATE UNIQUE CLUSTERED INDEX PK_SHIP1 ON #SHIP1(sSampleMaterialNo);

/*========== 2. 销售出货量（日维度）——复用同一扫描 ==========*/
SELECT
    I.sSampleMaterialNo,
    CAST(H.tConfirmTime AS DATE) AS dShipDate,
    SUM(CASE I.sUnit
            WHEN N'M'  THEN D.nOutLengthM  - ISNULL(D.nFreeQty,0)
            WHEN N'YD' THEN D.nOutLengthYD
            ELSE            D.nOutWeight   - ISNULL(D.nFreeQty,0)
        END) AS nShiptQty
INTO #SHIP
FROM dbo.mmOutHdr H WITH(NOLOCK)
INNER JOIN dbo.mmOutDtl D WITH(NOLOCK) ON H.uGUID = D.ummOutHdrGUID
INNER JOIN dbo.mmInDtl  I WITH(NOLOCK) ON D.ummInDtlGUID = I.uGUID
INNER JOIN dbo.mmStoreOutType O WITH(NOLOCK) ON H.ummStoreOutTypeGUID = O.uGUID
INNER JOIN #SHIP1 S ON S.sSampleMaterialNo = I.sSampleMaterialNo
WHERE O.sStoreOutType IN ('销售发货','店铺销售','快销销售')
  AND H.tConfirmTime >= '2026-01-01'
GROUP BY I.sSampleMaterialNo, CAST(H.tConfirmTime AS DATE);

CREATE UNIQUE CLUSTERED INDEX PK_SHIP ON #SHIP(sSampleMaterialNo, dShipDate);


/*============================================================
  3. 入库数量
============================================================*/
SELECT
    B.sSampleMaterialNo,
    CAST(A.tStoreInTime AS DATE) AS dInDate,
    SUM(CASE B.sUnit
            WHEN N'M'  THEN B.nInLengthM
            WHEN N'YD' THEN B.nInLengthYD
            ELSE            B.nInWeight
        END) AS nInQty
INTO #IN
FROM dbo.mmInHdr A WITH(NOLOCK)
INNER JOIN dbo.mmInDtl        B WITH(NOLOCK) ON B.ummInHdrGUID = A.uGUID
INNER JOIN dbo.mmStoreInType  C WITH(NOLOCK) ON C.uGUID = A.ummStoreInTypeGUID
INNER JOIN #SHIP1             S ON S.sSampleMaterialNo = B.sSampleMaterialNo
WHERE A.sStoreInStatus = 'CFM'
  AND A.tStoreInTime >= '2026-01-01'
  AND C.sStoreInType IN ('采购入库','免检入库','检验入库')
GROUP BY B.sSampleMaterialNo, CAST(A.tStoreInTime AS DATE);

CREATE UNIQUE CLUSTERED INDEX PK_IN ON #IN(sSampleMaterialNo, dInDate);


/*============================================================
  4. 采购合同下单量
============================================================*/
SELECT
    B.sSampleMaterialNo,
    CAST(A.tAuditTime AS DATE) AS dPODate,
    SUM(B.nQty) AS nPOQty
INTO #PO
FROM dbo.pbContractHdr A WITH(NOLOCK)
INNER JOIN dbo.mmPurchaseContractDtl B WITH(NOLOCK) ON A.uGUID = B.upbContractHdrGUID
INNER JOIN #SHIP1                    S ON S.sSampleMaterialNo = B.sSampleMaterialNo
WHERE A.bUsable = 1
  AND A.sContractType IN ('成品布采购合同','成品布外加工合同')
  AND A.sStatus = N'采购已审核'
  AND A.tAuditTime >= '2026-01-01'
GROUP BY B.sSampleMaterialNo, CAST(A.tAuditTime AS DATE);

CREATE UNIQUE CLUSTERED INDEX PK_PO ON #PO(sSampleMaterialNo, dPODate);


/*============================================================
  5. 销售订单量（采购销售 / 库存销售 / 剔除广东采购计划）
============================================================*/
SELECT
    B.sSampleMaterialNo,
    CAST(A.dAuditDate AS DATE) AS dOrderDate,
    SUM(CASE WHEN A.sOrderType = 'A' THEN B.nQty ELSE 0 END) AS nPOQty,    /*采购销售订单量*/
    SUM(CASE WHEN A.sOrderType = 'B' THEN B.nQty ELSE 0 END) AS nStockQty, /*库存销售订单量*/
    SUM(CASE WHEN D.sCustomerName LIKE '%广东采购计划%' THEN 0 ELSE B.nQty END) AS nGDQty /*剔除计划用户*/
INTO #SO
FROM dbo.sdOrderHdr A WITH(NOLOCK)
INNER JOIN dbo.sdOrderDtl B WITH(NOLOCK) ON B.usdOrderHdrGUID = A.uGUID AND B.bUsable = 1
LEFT  JOIN dbo.pbCustomer D WITH(NOLOCK) ON D.uGUID = A.upbCustomerGUID
INNER JOIN #SHIP1        S ON S.sSampleMaterialNo = B.sSampleMaterialNo
WHERE A.bUsable = 1
  AND A.dAuditDate >= '2026-01-01'
  AND A.sOrderType IN ('A','B')
GROUP BY B.sSampleMaterialNo, CAST(A.dAuditDate AS DATE);

CREATE UNIQUE CLUSTERED INDEX PK_SO ON #SO(sSampleMaterialNo, dOrderDate);


/*============================================================
  6. 销售订单借货量
============================================================*/
SELECT
    B.sSampleMaterialNo,
    CAST(A.tConfirmTime AS DATE) AS dBorrowDate,
    SUM(B.nBorrowQty) AS nBorrowQty
INTO #Borrow
FROM dbo.mmBorrowHdr A WITH(NOLOCK)
INNER JOIN dbo.mmBorrowDtl B WITH(NOLOCK) ON B.ummBorrowHdrGUID = A.uGUID
INNER JOIN #SHIP1          S ON S.sSampleMaterialNo = B.sSampleMaterialNo
WHERE A.tConfirmTime >= '2026-01-01'
GROUP BY B.sSampleMaterialNo, CAST(A.tConfirmTime AS DATE);

CREATE UNIQUE CLUSTERED INDEX PK_Borrow ON #Borrow(sSampleMaterialNo, dBorrowDate);


/*============================================================
  7. 合并输出（Keys UNION + LEFT JOIN Agg，替代 5 表 FULL JOIN）
============================================================*/
;WITH Keys AS (
    SELECT sSampleMaterialNo, dShipDate   AS dTranDate FROM #SHIP
    UNION
    SELECT sSampleMaterialNo, dInDate     FROM #IN
    UNION
    SELECT sSampleMaterialNo, dPODate     FROM #PO
    UNION
    SELECT sSampleMaterialNo, dOrderDate  FROM #SO
    UNION
    SELECT sSampleMaterialNo, dBorrowDate FROM #Borrow
),
Agg AS (
    SELECT sSampleMaterialNo, dShipDate   AS dTranDate, 'SHIP'   AS Metric, nShiptQty  AS v FROM #SHIP
    UNION ALL
    SELECT sSampleMaterialNo, dInDate,                  'IN',              nInQty          FROM #IN
    UNION ALL
    SELECT sSampleMaterialNo, dPODate,                  'PO',              nPOQty          FROM #PO
    UNION ALL
    SELECT sSampleMaterialNo, dOrderDate,               'ORDPO',           nPOQty          FROM #SO
    UNION ALL
    SELECT sSampleMaterialNo, dOrderDate,               'STOCK',           nStockQty       FROM #SO
    UNION ALL
    SELECT sSampleMaterialNo, dOrderDate,               'GD',              nGDQty          FROM #SO
    UNION ALL
    SELECT sSampleMaterialNo, dBorrowDate,              'BORROW',          nBorrowQty      FROM #Borrow
)
SELECT
    K.sSampleMaterialNo,
    K.dTranDate,
    ISNULL(SUM(CASE WHEN A.Metric = 'SHIP'   THEN A.v END), 0) AS nShiptQty,
    ISNULL(SUM(CASE WHEN A.Metric = 'IN'     THEN A.v END), 0) AS nInQty,
    ISNULL(SUM(CASE WHEN A.Metric = 'PO'     THEN A.v END), 0) AS nPOQty,
    ISNULL(SUM(CASE WHEN A.Metric = 'ORDPO'  THEN A.v END), 0) AS nOrdPOQty,
    ISNULL(SUM(CASE WHEN A.Metric = 'STOCK'  THEN A.v END), 0) AS nStockQty,
    ISNULL(SUM(CASE WHEN A.Metric = 'GD'     THEN A.v END), 0) AS nGDQty,
    ISNULL(SUM(CASE WHEN A.Metric = 'BORROW' THEN A.v END), 0) AS nBorrowQty
FROM Keys K
LEFT JOIN Agg A
       ON A.sSampleMaterialNo = K.sSampleMaterialNo
      AND A.dTranDate         = K.dTranDate
GROUP BY K.sSampleMaterialNo, K.dTranDate
ORDER BY K.dTranDate, K.sSampleMaterialNo;


/*============================================================
  8. 清理
============================================================*/
DROP TABLE #SHIP1, #SHIP, #IN, #PO, #SO, #Borrow;