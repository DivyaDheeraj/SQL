create  database pan_card;

use pan_card;

create table stg_pan_number_dataset
(
Pan_Numbers  text
);

set global LOCAL_INFILE=ON;

LOAD DATA LOCAL INFILE 'C:/Users/DELL/OneDrive/Desktop/pan_card_validation_dataset.csv'
INTO TABLE stg_pan_number_dataset
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 LINES;


SHOW VARIABLES LIKE 'secure_file_priv';

select * from stg_pan_number_dataset;

-- 1..Data Cleaning and Preprocessing --

-- Identify and handle missing data --

select * from stg_pan_number_dataset
where Pan_Numbers is null

-- Check for duplicates --

select pan_numbers , count(1) 
from stg_pan_number_dataset
group by pan_numbers
having count(1) > 1;

--  Handle leading/trailing spaces --

select * from stg_pan_number_dataset 
where pan_numbers <> trim(pan_numbers)

--  Correct letter case --

 select * from stg_pan_number_dataset 
where pan_numbers <> upper(pan_numbers)

-- cleaned pan numbers --

select distinct upper(trim(pan_numbers)) as pan_numbers
from stg_pan_number_dataset
where Pan_Numbers is not null
and trim(pan_numbers) <> ''

--  2..PAN Format Validation --

-- Function to check if adjacent characters are the same --

DROP FUNCTION IF EXISTS fn_check_adjacent_characters;

DELIMITER $$

CREATE FUNCTION fn_check_adjacent_characters(p_str TEXT)
RETURNS BOOLEAN
DETERMINISTIC
BEGIN
    DECLARE i INT DEFAULT 1;
    DECLARE str_length INT;
    
    SET str_length = CHAR_LENGTH(p_str);
    
    WHILE i < str_length DO
        IF SUBSTRING(p_str, i, 1) = SUBSTRING(p_str, i + 1, 1) THEN
            RETURN TRUE; -- adjacent characters found
        END IF;
        SET i = i + 1;
    END WHILE;
    
    RETURN FALSE; -- no adjacent characters
END$$

DELIMITER ;

SELECT fn_check_adjacent_characters('BFGJW');   -- returns 0 (false)

-- function to check if sequencial characters are used 

DROP FUNCTION IF EXISTS fn_check_sequencial_characters;

DELIMITER $$

CREATE FUNCTION fn_check_sequencial_characters(p_str TEXT)
RETURNS BOOLEAN
DETERMINISTIC
BEGIN
    DECLARE i INT DEFAULT 1;
    DECLARE str_length INT;

    SET str_length = CHAR_LENGTH(p_str);

    WHILE i < str_length DO
        IF ASCII(SUBSTRING(p_str, i+1, 1)) - ASCII(SUBSTRING(p_str, i, 1)) <> 1 THEN
            RETURN FALSE; -- not sequential
        END IF;
        SET i = i + 1;
    END WHILE;

    RETURN TRUE; -- sequential
END$$

DELIMITER ;

SELECT fn_check_sequencial_characters('ABCDE');  -- 1 (true)

-- Regular expression to validation the pattren or structure of Pan Number

SELECT *
FROM stg_pan_number_dataset
WHERE pan_numbers REGEXP '^[A-Z]{5}[0-9]{4}[A-Z]$';

-- valid and Invalid PAN Cattegorization
create or replace view vw_valid_invalid_pans
as
WITH cte_cleaned_pan AS (
         SELECT DISTINCT UPPER(TRIM(pan_numbers)) AS pan_numbers
         FROM stg_pan_number_dataset
         WHERE pan_numbers IS NOT NULL
	     AND TRIM(pan_numbers) <> ''),
	 cte_valid_pan as
       (SELECT *
         FROM cte_cleaned_pan
         WHERE fn_check_adjacent_characters(pan_numbers) = FALSE
         AND fn_check_sequencial_characters(SUBSTRING(pan_numbers, 1, 5)) = FALSE
         AND fn_check_sequencial_characters(SUBSTRING(pan_numbers, 6, 4)) = FALSE
         AND pan_numbers REGEXP '^[A-Z]{5}[0-9]{4}[A-Z]$')
select cln.pan_numbers
, case when vld.pan_numbers is not null
            then 'Valid PAN'
       else 'Invalid PAN'
  end as status 
  from cte_cleaned_pan cln
  left join cte_valid_pan vld on vld.pan_numbers = cln.pan_numbers

select * from vw_valid_invalid_pans;

-- Summary Report

with cte as
  (SELECT 
    (SELECT COUNT(*) FROM stg_pan_number_dataset) AS total_processed_records,
    SUM(CASE WHEN status = 'Valid PAN' THEN 1 ELSE 0 END) AS total_valid_pans,
    SUM(CASE WHEN status = 'Invalid PAN' THEN 1 ELSE 0 END) AS total_invalid_pans
FROM vw_valid_invalid_pans)
select total_processed_records,total_valid_pans,total_invalid_pans,
  ( total_processed_records - (total_valid_pans + total_invalid_pans)) as total_missing_pans
  from cte;
