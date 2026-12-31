select
    t.transactionID,
    t.franchiseID,
    t.transaction_date,
    t.quantity,
    t.totalPrice
from {{ ref('stg_transactions') }} t