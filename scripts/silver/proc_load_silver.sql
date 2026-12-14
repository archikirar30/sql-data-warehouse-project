/*
========================================================
Stored Procedure: Load Silver Layer (Source -> Silver)
========================================================
Script Purpose:
  This stored procedure performs the ETL (Extract, Transform , Load) process to 
  populate the 'silver' schema table from 'bronze' schema
  It performs the following actions:
  - Truncate silver table
  - Insert transformed and cleaned data from bronze into silver table

Parameters:
  None.
This stored procedure does not accept any parameters or return any values.

Usage Example:
  EXEC silver.load_silver;
======================================================
*/

CREATE OR ALTER PROCEDURE silver.load_silver AS
BEGIN 
	DECLARE @start_time DATETIME, @end_time DATETIME, @silver_start_time DATETIME, @silver_end_time DATETIME;
	BEGIN TRY
		SET @silver_start_time = GETDATE()

		PRINT '==============================='
		PRINT 'Loading Silver Layer'
		PRINT '==============================='

		PRINT '-------------------------------'
		PRINT 'Loading CRM Tables'
		PRINT '-------------------------------'

		SET @start_time = GETDATE()
		PRINT '>> Truncating Data Info : silver.crm_cust_info'
		TRUNCATE TABLE silver.crm_cust_info
		
		PRINT '>> Inserting Data Info: silver.crm_cust_info'
		INSERT INTO silver.crm_cust_info (
			cst_id,
			cst_key,
			cst_firstname,
			cst_lastname,
			cst_marital_status,
			cst_gndr,
			cst_create_date)

		SELECT 
			cst_id,
			cst_key,
			TRIM(cst_firstname),
			TRIM(cst_lastname),
			CASE WHEN UPPER(TRIM(cst_marital_status)) = 'S' THEN 'Single'
				WHEN UPPER(TRIM(cst_marital_status)) = 'M' THEN 'Married'
				ELSE 'n/a'
			END cst_marital_status,-- Normalize marital status values to readable format
			CASE WHEN UPPER(TRIM(cst_gndr)) = 'F' THEN 'Female'
				WHEN UPPER(TRIM(cst_gndr)) = 'M' THEN 'Male'
				ELSE 'n/a'
			END cst_gndr,-- Normalize gender values to readable format
			cst_create_date
		FROM (
			SELECT 
				*,
				ROW_NUMBER() OVER (PARTITION BY cst_id ORDER BY cst_create_date DESC) AS flag_last
			FROM bronze.crm_cust_info
			WHERE cst_id IS NOT NULL)t 
		WHERE flag_last = 1

		SET @end_time = GETDATE()
		PRINT '>>> Load Duration :'+ CAST(DATEDIFF(second,@start_time, @end_time) AS NVARCHAR) + 'seconds';
		PRINT '>>> -----------------------'


		PRINT '>> Truncating Data Info : silver.crm_prd_info'
		TRUNCATE TABLE silver.crm_prd_info
		PRINT '>> Inserting Data Info: silver.crm_prd_info'
		INSERT INTO silver.crm_prd_info (
			prd_id,
			cat_id,
			prd_key,
			prd_nm,
			prd_cost,
			prd_line,
			prd_start_date,
			prd_end_date
		)
		SELECT 
			prd_id,
			REPLACE(SUBSTRING(prd_key,1,5),'-' ,'_') AS cat_id,-- Extract category ID
			SUBSTRING(prd_key,7,LEN(prd_key)) AS prd_key, -- Extract product key
			prd_nm,
			ISNULL(prd_cost,0) AS prd_cost,
			CASE UPPER(TRIM(prd_line)) 
				WHEN 'M' THEN 'Mountain'
				WHEN 'R' THEN 'Road'
				WHEN 'S' THEN 'Other Sales'
				WHEN 'T' THEN 'Touring'
				ELSE 'n/a'
			END AS prd_line, -- Map product line codes to descriptive values
			CAST(prd_start_date AS DATE) AS prd_start_date,
			CAST(
				LEAD(prd_start_date) OVER (PARTITION BY prd_key ORDER BY prd_start_date)-1 
				AS DATE) 
				AS prd_end_date -- Calculate end date as one day before the next start date
		FROM bronze.crm_prd_info;

		SET @start_time = GETDATE()
		PRINT '>> Truncating Data Info : silver.crm_sales_details'
		TRUNCATE TABLE silver.crm_sales_details
		PRINT '>> Inserting Data Info: silver.crm_sales_details'
		INSERT INTO silver.crm_sales_details(
			sls_ord_num,
			sls_prd_key,
			sls_cust_id,
			sls_order_date,
			sls_ship_date,
			sls_due_date,
			sls_sales,
			sls_quantity,
			sls_price
			)
		SELECT
			sls_ord_num,
			sls_prd_key,
			sls_cust_id,
			CASE WHEN sls_order_date = 0 OR len(sls_order_date) !=8 THEN NULL
				ELSE CAST(CAST(sls_order_date AS NVARCHAR)AS DATE)
			END AS sls_order_date,
			CASE WHEN sls_ship_date = 0 OR len(sls_ship_date) !=8 THEN NULL
				ELSE CAST(CAST(sls_ship_date AS NVARCHAR)AS DATE)
			END AS sls_ship_date,
			CASE WHEN sls_due_date = 0 OR len(sls_due_date) !=8 THEN NULL
			ELSE CAST(CAST(sls_due_date AS NVARCHAR)AS DATE)
			END AS sls_due_date,
			CASE WHEN sls_sales IS NULL OR sls_sales != sls_quantity * ABS(sls_price)
				THEN sls_quantity * ABS(sls_price)
				ELSE sls_sales
			END AS sls_sales,
			sls_quantity,
			CASE WHEN sls_price IS NULL OR sls_price <=0
				THEN sls_sales / NULLIF(sls_quantity,0)
				ELSE sls_price
			END AS sls_price
		FROM bronze.crm_sales_details

		SET @end_time = GETDATE();
		PRINT '>>> Load Duration :'+ CAST(DATEDIFF(second,@start_time, @end_time) AS NVARCHAR) + 'seconds';
		PRINT '>>> -----------------------'

		SET @start_time = GETDATE()
		PRINT '>> Truncating Data Info : silver.erp_cust_az12'
		TRUNCATE TABLE silver.erp_cust_az12
		PRINT '>> Inserting Data Info: silver.erp_cust_az12'
		INSERT INTO silver.erp_cust_az12(
			cid,
			bdate,
			gen)
			SELECT 
				CASE WHEN cid LIKE 'NAS%' THEN SUBSTRING(CID, 4,LEN(cid))
					ELSE cid
				END AS cid,-- Remove 'NAS' prefix if present 
				CASE WHEN bdate > GETDATE() THEN NULL
					ELSE bdate
				END AS bdate,-- Set future birthday to NULL
				CASE WHEN UPPER(TRIM(gen)) IN ('F', 'Female') THEN 'Female'
					WHEN UPPER(TRIM(gen)) IN ('M','Male') THEN 'Male'
					ELSE 'n/a'
				END AS gen -- Normalize gender values and handle unknown cases
			FROM bronze.erp_cust_az12
		SET @end_time = GETDATE();
		PRINT '>>> Load Duration :'+ CAST(DATEDIFF(second,@start_time, @end_time) AS NVARCHAR) + 'seconds';
		PRINT '>>> -----------------------'

		SET @start_time = GETDATE()
		PRINT '>> Truncating Data Info : silver.erp_loc_a101'
		TRUNCATE TABLE silver.erp_loc_a101
		PRINT '>> Inserting Data Info: silver.erp_loc_a101'
		INSERT INTO silver.erp_loc_a101(
			cid,
			cntry)
			SELECT 
				REPLACE(cid, '-','') AS cid,
				CASE WHEN TRIM(cntry) = 'DE' THEN 'Germany'
					WHEN TRIM(cntry) IN ('US','USA') THEN ' United States'
					WHEN TRIM(cntry) = '' OR cntry IS NULL THEN 'n/a'
					ELSE TRIM(cntry)
				END AS cntry -- Normalize and handle missing or blank country codes
			FROM bronze.erp_loc_a101
		SET @end_time = GETDATE();
		PRINT '>>> Load Duration :'+ CAST(DATEDIFF(second,@start_time, @end_time) AS NVARCHAR) + 'seconds';
		PRINT '>>> -----------------------'

		SET @start_time = GETDATE()
		PRINT '>> Truncating Data Info : silver.erp_px_cat_g1v2'
		TRUNCATE TABLE silver.erp_px_cat_g1v2
		PRINT '>> Inserting Data Info: silver.erp_px_cat_g1v2'
		INSERT INTO silver.erp_px_cat_g1v2(
			id,
			cat,
			subcat,
			maintenance)
			SELECT 
				id,
				cat,
				subcat,
				maintenance
			FROM bronze.erp_px_cat_g1v2
		SET @end_time = GETDATE();
		PRINT '>>> Load Duration :'+ CAST(DATEDIFF(second,@start_time, @end_time) AS NVARCHAR) + 'seconds';
		PRINT '>>> -----------------------'
		
		SET @silver_end_time = GETDATE();
		PRINT '============================='
		PRINT 'Loading Silver Layer is completed';
		PRINT '- TOTAL LOAD DURATION:'+CAST(DATEDIFF(second,@silver_start_time, @silver_end_time) AS NVARCHAR)+'seconds';
		PRINT '============================='
	END TRY
	BEGIN CATCH
		PRINT '============================='
		PRINT 'ERROR OCCURED DURING LOADING SILVER LAYER'
		PRINT 'Error Message' + ERROR_MESSAGE();
		PRINT 'Error Message' + CAST (ERROR_NUMBER() AS NVARCHAR);
		PRINT 'Error Message' + CAST (ERROR_STATE() AS NVARCHAR);
		PRINT '============================='
	END CATCH
END
