SHOW GLOBAL VARIABLES LIKE 'local_infile';
use ecommercecustomeranalysis;
show tables;
drop table year20092010;
DROP TABLE IF EXISTS online_retail;
CREATE TABLE online_retail (
    invoice       VARCHAR(10),
    stock_code    VARCHAR(20),
    description   VARCHAR(255),
    quantity      INT,
    invoice_date  DATETIME,
    price         DECIMAL(10,3),
    customer_id   INT NULL,
    country       VARCHAR(50)
) CHARACTER SET utf8mb4;

LOAD DATA LOCAL INFILE 'E:/MysqlFileVidya/MysqlProjects/IKEA Gifting Dataset/online_retail_II page 1.csv'
INTO TABLE online_retail
 -- the file's encoding (what you asked about earlier)
CHARACTER SET latin1                      
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 LINES
(invoice, stock_code, @desc, quantity, @dt, price, @cust, country)
SET description  = NULLIF(@desc, ''),
    invoice_date = STR_TO_DATE(@dt, '%d-%m-%Y %H:%i'),
    customer_id  = NULLIF(@cust, '');

SELECT COUNT(*) FROM online_retail; 
--  --   --    -- 
show tables;
DROP TABLE IF EXISTS online_retail_page2;
CREATE TABLE online_retail_page2 (
    invoice       VARCHAR(10),
    stock_code    VARCHAR(20),
    description   VARCHAR(255),
    quantity      INT,
    invoice_date  DATETIME,
    price         DECIMAL(10,3),
    customer_id   INT NULL,
    country       VARCHAR(50)
) CHARACTER SET utf8mb4;
-- Loading page2 dataset 
LOAD DATA LOCAL INFILE 'E:/MysqlFileVidya/MysqlProjects/IKEA Gifting Dataset/online_retail_II page 2.csv'
INTO TABLE online_retail_page2
 -- the file's encoding (what you asked about earlier)
CHARACTER SET latin1                      
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 LINES
(invoice, stock_code, @desc, quantity, @dt, price, @cust, country)
SET description  = NULLIF(@desc, ''),
    invoice_date = STR_TO_DATE(@dt, '%d-%m-%Y %H:%i'),
    customer_id  = NULLIF(@cust, '');

select * from online_retail;
select * from online_retail_page2;

--  -- Putting all data into one table   
create table retailcombined like online_retail;
insert into retailcombined 
select * from online_retail;
 --  From 2nd table 
insert into retailcombined
select * from online_retail_page2;

-- checking combined data 
SELECT * FROM retailcombined;
select count(*) from retailcombined 
where invoice_date is null;
select count(*) from retailcombined 
where price is null;

-- DataExploration --  
-- Missing Customerid
select count(*) as missing_customerid
from retailcombined where customer_id is null; 

-- Negative or Zero Quantity
select count(*) as negative_quant
from retailcombined where quantity <=0;

-- Missing Description
select count(*) as missing_desc
from retailcombined where
description is null;  

-- truncate table retailcombined;
show tables;
-- Exact DuplicateRows--
select invoice,stock_code,description,quantity,invoice_date,price,customer_id,country,count(*) from retailcombined
group by invoice,stock_code,description,quantity,invoice_date,price,customer_id,country
having count(*)>1;

--  Final Cleaned Table

create table retailcleaned AS
with deduped as
(
   select *,
           row_number() over
           (
               partition by
                   invoice,
                   stock_code,
                   description,
                   quantity,
                   invoice_date,
                   price,
                   customer_id,
                   country
               order by invoice
           ) as rowno
    from retailcombined
)
select
    invoice,
    stock_code,
    description,
    quantity,
    invoice_date,
    price,
    customer_id,
    country
from deduped
where rowno = 1;
--   --  --   --  --   
use ecommercecustomeranalysis;
SELECT COUNT(*) FROM retailcleaned;
SELECT * FROM retailcleaned;

-- RFM ANALYSIS--
select
    customer_id,

    -- Recency
    datediff(
        '2011-12-10',
        max(invoice_date)
    ) as Recency,

    -- Frequency
    count(distinct invoice) as Frequency,

    -- Monetary
    sum(quantity * price) as Monetary

from retailcleaned

where customer_id is not null
and quantity > 0

group by customer_id;  

-- Assigning RFM SCORES

with rfm as
(
    select
        customer_id,
        datediff('2011-12-10', max(invoice_date)) as Recency,
        count(distinct invoice) as Frequency,
        sum(quantity * price) as Monetary

    from retailcleaned

    where customer_id is not null
    and quantity > 0

    group by customer_id
),

rfm_scores as
(
    select *,

        ntile(5) over (
            order by Recency desc
        ) as R_Score,

        ntile(5) over (
            order by Frequency asc
        ) as F_Score,

        ntile(5) over (
            order by Monetary asc
        ) as M_Score

    from rfm
)

select *
from rfm_scores; 

-- CustomerSegmentations--
with rfm as
(
    select
        customer_id,
        datediff('2011-12-10', max(invoice_date)) as Recency,
        count(distinct invoice) as Frequency,
        sum(quantity * price) as Monetary

    from retailcleaned

    where customer_id is not null
    and quantity > 0

    group by customer_id
),

rfm_scores as
(
    select *,
        ntile(5) over (order by Recency desc) AS R_Score,
        ntile(5) over (order by Frequency asc) AS F_Score,
        ntile(5) over (order by Monetary asc) AS M_Score
    from rfm
)

select *,
    case

        when R_Score >= 4 and F_Score >= 4 and M_Score >= 4
            then 'Champions'

        when R_Score >= 3 and F_Score >= 3
            then 'Loyal'

        when R_Score <= 2 and F_Score >= 3
            then 'At Risk'

        when R_Score >= 4 and F_Score <= 2
            then 'New'

        when R_Score = 3 and F_Score <= 2
            then 'Needs Attention'

        else 'Lost'

    end as Customer_Segment,
	
    case
        when Recency > 90 then 1
        else 0
    end as IsChurned
    
from rfm_scores;  
--  --  --  --  --  --  --  -- 
select
    *,
    date_format(invoice_date, '%Y-%m-01') as InvoiceMonth,
    quantity * price as Revenue
from online_retail
where customer_id is not null
and Quantity > 0;

-- -- Merge RFM segmentation with transaction data(Online_retail) -- --
create table ecommercedashboarddata as

with rfm as
(
    select
        customer_id,
        datediff('2011-12-10', max(invoice_date)) as recency,
        count(distinct invoice) as frequency,
        sum(quantity * price) as monetary

    from retailcleaned

    where customer_id is not null
    and quantity > 0

    group by customer_id
),

rfm_scores as
(
    select *,
        ntile(5) over (order by recency desc) as r_score,
        ntile(5) over (order by frequency asc) as f_score,
        ntile(5) over (order by monetary asc) as m_score

    from rfm
),

rfm_segmented as
(
    select *,
        case
            when r_score >= 4 and f_score >= 4 and m_score >= 4
                then 'Champions'
            when r_score >= 3 and f_score >= 3
                then 'Loyal'
            when r_score <= 2 and f_score >= 3
                then 'At Risk'
            when r_score >= 4 and f_score <= 2
                then 'New'
            when r_score = 3 and f_score <= 2
                then 'Needs Attention'
            else 'Lost'
        end as segment,

        case
            when recency > 90 then 1
            else 0
        end as ischurned

    from rfm_scores
)

select
    t.*,

    date_format(t.invoice_date, '%Y-%m-01') as invoicemonth,

    (t.quantity * t.price) as revenue,

    r.recency,
    r.frequency,
    r.monetary,

    r.r_score,
    r.f_score,
    r.m_score,

    r.segment,
    r.ischurned

from retailcleaned as t

left join rfm_segmented as r
    on t.customer_id = r.customer_id

where t.customer_id is not null
and t.quantity > 0;


-- QUESTIONS Generated Chatgpt-- 

-- 1. Find the total number of customers in each segment.
-- 2. Find which segment contributes the highest revenue.
-- 3. Find the top 10 customers by Monetary value.
-- 4. Calculate the average Recency of each segment.
-- 5. Find the percentage of customers who are At Risk or Lost.

-- 1. Find the total number of customers in each segment.
select segment ,count(*) from ecommercedashboarddata
group by segment; 
-- 2. Find which segment contributes the highest revenue.
select segment,sum(revenue) as totalrev
from ecommercedashboarddata
group by segment
order by totalrev desc
limit 1;
-- 3. Find the top 10 customers by Monetary value.
select customer_id,sum(monetary) as totalMon
from ecommercedashboarddata
group by customer_id
order by totalMon desc
limit 10;
-- 4. Calculate the average Recency of each segment.
select segment,avg(recency) from ecommercedashboarddata
group by segment;
-- 5. Find the percentage of customers who are At Risk or Lost.
select
round(
(select count(distinct customer_id) from ecommercedashboarddata
where segment in ('at risk','lost'))*100
/
(select count(distinct customer_id) from ecommercedashboarddata)
,2) as percentage;


--  --  Downloading Data For PoerBIDashboard--  -- 
SHOW VARIABLES LIKE 'secure_file_priv';

SELECT
    'invoice' AS invoice,
    'stock_code' AS stock_code,
    'description' AS description,
    'quantity' AS quantity,
    'invoice_date' AS invoice_date,
    'price' AS price,
    'customer_id' AS customer_id,
    'country' AS country,
    'invoicemonth' AS invoicemonth,
    'revenue' AS revenue,
    'recency' AS recency,
    'frequency' AS frequency,
    'monetary' AS monetary,
    'r_score' AS r_score,
    'f_score' AS f_score,
    'm_score' AS m_score,
    'segment' AS segment,
    'ischurned' AS ischurned

UNION ALL

SELECT
    invoice,
    stock_code,
    description,
    quantity,
    invoice_date,
    price,
    customer_id,
    country,
    invoicemonth,
    revenue,
    recency,
    frequency,
    monetary,
    r_score,
    f_score,
    m_score,
    segment,
    ischurned
FROM ecommercedashboarddata
INTO OUTFILE
'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/ecommercedashboarddata_fixed.csv'

FIELDS TERMINATED BY ','
ENCLOSED BY '"'
ESCAPED BY '"'

LINES TERMINATED BY '\r\n';



















