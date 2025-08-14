use database data_crisp_backup;
use schema crisp_sample;

select * from DATA_CRISP_BACKUP.CRISP_SAMPLE.COPY_HARMONIZED_RETAILER_INVENTORY_DC;

-- ====================================================================================
-- About this table HARMONIZED_RETAILER_INVENTORY_DC
-- Total Rows: 763,000
-- Distinct Values:
--   * Retailer: 2
--   * Product ID: 291
--   * Distribution Center: 80
--   * Supplier: 3
--   * Market: 1
--   * Account: 1
-- Key Metrics - On Hand Quantity
-- ====================================================================================


-- ####################################################################################
-- ####################################################################################
-- ##                                                                                ##
-- ## AGGREGATION POLICIES                                                           ##
-- ##                                                                                ##
-- ## Prevent data consumers from seeing rows of data unless they have been          ##
-- ## aggregated to a minimum #, for example, Minimum of 50 households in any        ##
-- ## single aggregate                                                               ##
-- ##                                                                                ##
-- ####################################################################################
-- ####################################################################################


-- ====================================================================================
-- Create Aggregation Policies
-- ====================================================================================

CREATE AGGREGATION POLICY aggregates_of_five
  AS () RETURNS AGGREGATION_CONSTRAINT ->
  AGGREGATION_CONSTRAINT(MIN_GROUP_SIZE => 5);

CREATE AGGREGATION POLICY aggregates_of_ten
  AS () RETURNS AGGREGATION_CONSTRAINT ->
  AGGREGATION_CONSTRAINT(MIN_GROUP_SIZE => 10);

-- ====================================================================================
-- Apply the aggregation policies
-- ====================================================================================

-- Create a new table so we can compare with and without policies
CREATE OR REPLACE TABLE COPY_HARMONIZED_RETAILER_INVENTORY_DC_AGG_POLICY as
    SELECT * FROM COPY_HARMONIZED_RETAILER_INVENTORY_DC;

-- Apply the minimum 5 aggregate policy to distribution center ID
ALTER TABLE COPY_HARMONIZED_RETAILER_INVENTORY_DC_AGG_POLICY
  ADD AGGREGATION POLICY aggregates_of_five
  ENTITY KEY (DISTRIBUTION_CENTER_ID);

ALTER TABLE COPY_HARMONIZED_RETAILER_INVENTORY_DC_AGG_POLICY
  ADD AGGREGATION POLICY aggregates_of_ten
  ENTITY KEY (PRODUCT_ID);

-- Check the policies applied to the table
SELECT *
FROM TABLE(INFORMATION_SCHEMA.POLICY_REFERENCES(
    REF_ENTITY_NAME => 'DATA_CRISP_BACKUP.CRISP_SAMPLE.COPY_HARMONIZED_RETAILER_INVENTORY_DC_AGG_POLICY',
    REF_ENTITY_DOMAIN => 'TABLE'
));

-- ====================================================================================
-- Test the aggregation policies
-- ====================================================================================

-- Access the query via the secured table
select 
    supplier, 
    case when product_id > 2333352589287099744 then 'Product Group 1'
         else 'Product Group 2'
    end as product_types,
    count(*) as num_rows,
    count(distinct distribution_center_id) as num_dcs,
    count(distinct product_id) as num_products,
    sum(on_hand_quantity) from copy_HARMONIZED_RETAILER_INVENTORY_DC_agg_policy
group by all;

-- Same query from the non-secured table
select 
    supplier, 
    case when product_id > 2333352589287099744 then 'Product Group 1'
         else 'Product Group 2'
    end as product_types,
    count(*) as num_rows,
    count(distinct distribution_center_id) as num_dcs,
    count(distinct product_id) as num_products,
    sum(on_hand_quantity) from copy_HARMONIZED_RETAILER_INVENTORY_DC
group by all;

-- ====================================================================================
-- Summary of results
-- ====================================================================================

-- Secure table results in 4 rows where one row is nulled out for supplier and product_types
-- Non-Secure table results in 6 rows where 3 of the rows contain lineitems where
-- the number of distinct products is < 10. These 3 rows are combined into a NULL row in the Secure
-- instance