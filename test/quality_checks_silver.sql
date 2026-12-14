/*
============================================================================
Quality checks
============================================================================
Scrip Purpose:
  This script perfroms various quality checks for data consistency, accuracy, 
  and standardization across the 'silver'' schema
  It includes checks for:
  - Null or duplicate primary key
  - Unwanted spaces in string fields
  - Data standardization and consistency
  - Invalid date ranges and orders
  - Data consistency between related fields

Usage Notes:
  - Run these check after data loading silver layer
  - Investifate and resolve any discrepenacies found during the checks.
============================================================================
*/

-- ===================================
-- Checking - 'silver.crm_cust_info'
-- ===================================
-- Check for nulls or duplicates in primary key
-- expectation: No result
SELECT 
cst_id,
COUNT(*)
FROM silver.crm_cust_info
GROUP BY cst_id
HAVING COUNT(*)>1 OR cst_id IS NULL

--- Check for unwanted spaces
--- Expectation: No Results
SELECT cst_firstname
FROM silver.crm_cust_info
WHERE cst_firstname != TRIM(cst_firstname)

SELECT cst_lastname
FROM silver.crm_cust_info
WHERE cst_lastname != TRIM(cst_lastname)

SELECT cst_firstname, cst_lastname
FROM silver.crm_cust_info
WHERE cst_firstname != TRIM(cst_firstname) AND cst_lastname != TRIM(cst_lastname)

SELECT cst_gndr
FROM silver.crm_cust_info
WHERE cst_gndr != TRIM(cst_gndr)

-- Data Standardization & Consistency
SELECT DISTINCT cst_gndr
FROM silver.crm_cust_info

SELECT DISTINCT cst_marital_status
FROM silver.crm_cust_info

SELECT * FROM silver.crm_cust_info
  
-- ===================================
-- Checking - 'silver.crm_prd_info'
-- ===================================
-- Check for Nulls or Duplicates in Primary key
-- Expectation: No result
SELECT
prd_id,
COUNT(*)
FROM silver.crm_prd_info
GROUP BY prd_id
HAVING COUNT(*)>1 OR prd_id IS NULL

-- Check for unwanted spaces
-- Expectation: No result
SELECT prd_nm
FROM silver.crm_prd_info
WHERE prd_nm != TRIM(prd_nm)

-- Check for NULLS or Negative Numbers
-- Expectaion: No result
SELECT prd_cost
FROM silver.crm_prd_info
WHERE prd_cost <0 OR prd_cost IS NULL

-- Data Standarization & Consistency
SELECT DISTINCT prd_line
FROM silver.crm_prd_info

-- Check for Invalid Date Orders
SELECT *
FROM silver.crm_prd_info
WHERE prd_end_date < prd_start_date

SELECT *
FROM silver.crm_prd_info
  
-- ===================================
-- Checking - 'silver.crm_sales_info'
-- ===================================
-- Checkfor invalid DATE
SELECT
	NULLIF(sls_due_date,0) AS sls_due_date
FROM bronze.crm_sales_details
WHERE sls_due_date <=0 
OR LEN(sls_due_date) !=8 
OR sls_due_date>20500101 
OR sls_due_date <19000101

-- Check for invalid date orders
SELECT * 
FROM bronze.crm_sales_details
WHERE sls_order_date>sls_ship_date 
OR sls_order_date>sls_due_date

-- Check Data Consistency: Between Sales, Quantity and Price 
-- >> Sales = Quantity * Price
-- >> Values must not be NULL, ZERO OR NEGATIVE
SELECT DISTINCT
	sls_sales AS old_sales,
	sls_quantity,
	sls_price AS old_price,

	CASE WHEN sls_sales IS NULL OR sls_sales != sls_quantity * ABS(sls_price)
		THEN sls_quantity * ABS(sls_price)
		ELSE sls_sales
	END AS sls_sales,

	CASE WHEN sls_price IS NULL OR sls_price <=0
		THEN sls_sales / NULLIF(sls_quantity,0)
		ELSE sls_price
	END AS sls_price
FROM bronze.crm_sales_details
WHERE sls_sales != sls_quantity*sls_price
OR sls_sales IS NULL OR sls_quantity IS NULL OR sls_price IS NULL
OR sls_sales <= 0 OR sls_quantity <= 0 OR sls_price <= 0
ORDER BY sls_sales, sls_quantity, sls_price
  
-- ===================================
-- Checking - 'silver.erp_cust_az12'
-- ===================================
-- Data Standardization & Consistency
SELECT DISTINCT gen
FROM bronze.erp_cust_az12

-- Identify out of range dates
SELECT DISTINCT cid
FROM silver.erp_cust_az12
WHERE bdate <'1924-01-01' OR bdate>GETDATE()

-- Checking key relation
SELECT 
cid,
CASE WHEN cid LIKE 'NAS%' THEN SUBSTRING(CID, 4,LEN(cid))
	ELSE cid
END AS cid,
bdate,
gen
FROM silver.erp_cust_az12
WHERE CASE WHEN cid LIKE 'NAS%' THEN SUBSTRING(CID, 4,LEN(cid))
	ELSE cid
END NOT IN (SELECT DISTINCT cst_key FROM silver.crm_cust_info)

-- ===================================
-- Checking - 'silver.erp_loc_a101'
-- ===================================
--Data Standardization and Consistency
SELECT DISTINCT cntry
FROM silver.erp_loc_a101
ORDER BY cntry


SELECT * FROM silver.erp_loc_a101
SELECT cst_key FROM silver.crm_cust_info

-- ===================================
-- Checking - 'silver.erp_px_cat_g1v2'
-- ===================================
-- Check unwanted spaces
SELECT cat
FROM silver.erp_px_cat_g1v2
WHERE cat != TRIM(cat) 

SELECT subcat
FROM silver.erp_px_cat_g1v2
WHERE subcat != TRIM(subcat) 

SELECT maintenance
FROM silver.erp_px_cat_g1v2
WHERE maintenance != TRIM(maintenance) 

--- Check Data standardization and Consistency
SELECT DISTINCT maintenance
FROM silver.erp_px_cat_g1v2

SELECT DISTINCT cat
FROM silver.erp_px_cat_g1v2

SELECT DISTINCT subcat
FROM silver.erp_px_cat_g1v2
