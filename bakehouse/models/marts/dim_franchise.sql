select
    franchiseID,
    franchiseName,
    city
from {{ ref('stg_franchises') }}