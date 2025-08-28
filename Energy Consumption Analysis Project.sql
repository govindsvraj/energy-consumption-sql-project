CREATE DATABASE ENERGY_DB;
USE ENERGY_DB;

-- 1. country table
CREATE TABLE country (
    COUNTRYID VARCHAR(10) PRIMARY KEY,
    COUNTRY_NAME VARCHAR(100) UNIQUE
);

SELECT * FROM COUNTRY;

-- 2. emission table
CREATE TABLE emission (
    COUNTRY_NAME VARCHAR(100),
    ENERGY_TYPE VARCHAR(50),
    YEAR INT,
    EMISSION INT,
    PER_CAPITA_EMISSION DOUBLE,
    FOREIGN KEY (COUNTRY_NAME) REFERENCES Country(COUNTRY_NAME)
);

SELECT * FROM EMISSION;

-- 3. population table
CREATE TABLE population (
    COUNTRY_NAME VARCHAR(100),
    YEAR INT,
    VALUE DOUBLE,
    FOREIGN KEY (COUNTRY_NAME) REFERENCES country(COUNTRY_NAME)
);

SELECT * FROM POPULATION;

-- 4. production table
CREATE TABLE production (
    COUNTRY_NAME VARCHAR(100),
    ENERGY VARCHAR(50),
    YEAR INT,
    PRODUCTION INT,
    FOREIGN KEY (COUNTRY_NAME) REFERENCES country(COUNTRY_NAME)
);

SELECT * FROM PRODUCTION;

-- 5. gdp table
CREATE TABLE gdp (
    COUNTRY_NAME VARCHAR(100),
    YEAR INT,
    VALUE DOUBLE,
    FOREIGN KEY (COUNTRY_NAME) REFERENCES country(COUnTRY_NAME)
);

SELECT * FROM gdp;

-- 6. consumption table
CREATE TABLE consumption (
    COUNTRY_NAME VARCHAR(100),
    ENERGY VARCHAR(50),
    YEAR INT,
    CONSUMPTION INT,
    FOREIGN KEY (COUNTRY_NAME) REFERENCES country(COUNTRY_NAME)
);

SELECT * FROM CONSUMPTION;
SHOW TABLES;

-- checking null values in each table(after checking, replacing the query each time as there are 6 tables)
SELECT *
FROM production
WHERE country_name IS NULL
   OR energy IS NULL
   OR year IS NULL
   or production is null;
select * from production;

-- GENERAL AND COMPARATIVE ANALYSIS

-- 1. What is the total emission per country for the most recent year available?
SELECT 
    COUNTRY_NAME, 
    SUM(EMISSION) AS TOTAL_EMISSION
FROM emission
WHERE year = (
    SELECT MAX(YEAR) 
    FROM emission
)
GROUP BY COUNTRY_NAME
ORDER BY TOTAL_EMISSION DESC;


-- 2. What are the top 5 countries by GDP in the most recent year?
SELECT 
    COUNTRY_NAME, 
    YEAR, 
    VALUE AS GDP
FROM gdp
WHERE YEAR = (
    SELECT MAX(YEAR) 
    FROM gdp
)
ORDER BY VALUE DESC
LIMIT 5;

-- 3. Compare energy production and consumption by country and year. 
SELECT 
    P.COUNTRY_NAME,
    P.YEAR,
    SUM(P.PRODUCTION) AS TOTAL_PRODUCTION,
    SUM(C.CONSUMPTION) AS TOTAL_CONSUMPTION
FROM PRODUCTION P
JOIN CONSUMPTION C
    ON P.COUNTRY_NAME = C.COUNTRY_NAME
   AND P.YEAR = C.YEAR
GROUP BY P.COUNTRY_NAME, p.YEAR
ORDER BY P.COUNTRY_NAME, P.YEAR;

-- 4. Which energy types contribute most to emissions across all countries?
SELECT 
    ENERGY_TYPE,
    SUM(EMISSION) AS TOTAL_EMISSION
FROM emission
GROUP BY ENERGY_TYPE
ORDER BY TOTAL_EMISSION DESC;

--  TREND ANALYSIS OVER TIME

-- 1. How have global emissions changed year over year?
SELECT 
    year,
    SUM(emission) AS total_emission,
    ROUND(
        (SUM(emission) - LAG(SUM(emission)) OVER (ORDER BY year)) 
        / LAG(SUM(emission)) OVER (ORDER BY year) * 100, 2
    ) AS pct_change
FROM emission
GROUP BY year
ORDER BY year;

-- 2. What is the trend in GDP for each country over the given years?
SELECT 
    Country_name,
    year,
    Value AS GDP,
    ROUND(
        (Value - LAG(Value) OVER (PARTITION BY Country_name ORDER BY year)) 
        / LAG(Value) OVER (PARTITION BY Country_name ORDER BY year) * 100, 2
    ) AS pct_change
FROM gdp
ORDER BY Country_name, year;

-- 3. How has population growth affected total emissions in each country?
SELECT 
    p.COUNTRY_NAME,
    p.YEAR,
    p.VALUE AS Population,
    SUM(e.EMISSION) AS Total_Emissions,
    ROUND(SUM(e.EMISSION) / p.VALUE, 4) AS Emissions_Per_Capita
FROM population p
JOIN emission e 
    ON p.COUNTRY_NAME = e.COUNTRY_NAME
    AND p.YEAR = e.YEAR
GROUP BY p.COUNTRY_NAME, p.YEAR, p.VALUE
ORDER BY p.COUNTRY_NAME, p.YEAR;


-- 4. Has energy consumption increased or decreased over the years for major economies?
SELECT t.COUNTRY_NAME,
       r.start_year,
       c1.total_consumption AS start_consumption,
       r.end_year,
       c2.total_consumption AS end_consumption,
       CASE 
         WHEN c2.total_consumption > c1.total_consumption THEN 'Increased'
         WHEN c2.total_consumption < c1.total_consumption THEN 'Decreased'
         ELSE 'No change'
       END AS trend
FROM (
    SELECT g1.COUNTRY_NAME
    FROM gdp g1
    JOIN (
        SELECT COUNTRY_NAME, MAX(YEAR) AS max_year
        FROM gdp GROUP BY COUNTRY_NAME
    ) gm ON g1.COUNTRY_NAME = gm.COUNTRY_NAME AND g1.YEAR = gm.max_year
    ORDER BY g1.VALUE DESC
    LIMIT 10
) t
JOIN (
    SELECT COUNTRY_NAME, MIN(YEAR) AS start_year, MAX(YEAR) AS end_year
    FROM consumption GROUP BY COUNTRY_NAME
) r ON t.COUNTRY_NAME = r.COUNTRY_NAME
JOIN (
    SELECT COUNTRY_NAME, YEAR, SUM(CONSUMPTION) AS total_consumption
    FROM consumption GROUP BY COUNTRY_NAME, YEAR
) c1 ON c1.COUNTRY_NAME = r.COUNTRY_NAME AND c1.YEAR = r.start_year
JOIN (
    SELECT COUNTRY_NAME, YEAR, SUM(CONSUMPTION) AS total_consumption
    FROM consumption GROUP BY COUNTRY_NAME, YEAR
) c2 ON c2.COUNTRY_NAME = r.COUNTRY_NAME AND c2.YEAR = r.end_year
ORDER BY t.COUNTRY_NAME;


-- 5. What is the average yearly change in emissions per capita for each country?
WITH yearly_changes AS (
    SELECT
        COUNTRY_NAME,
        YEAR,
        PER_CAPITA_EMISSION,
        LEAD(PER_CAPITA_EMISSION) OVER (PARTITION BY COUNTRY_NAME ORDER BY YEAR) AS next_year_emission,
        LEAD(YEAR) OVER (PARTITION BY COUNTRY_NAME ORDER BY YEAR) AS next_year
    FROM emission
),
yearly_diff AS (
    SELECT
        COUNTRY_NAME,
        YEAR,
        next_year,
        (next_year_emission - PER_CAPITA_EMISSION) / (next_year - YEAR) AS yearly_change
    FROM yearly_changes
    WHERE next_year IS NOT NULL
)
SELECT
    COUNTRY_NAME,
    ROUND(AVG(yearly_change), 4) AS avg_yearly_change_per_capita
FROM yearly_diff
GROUP BY COUNTRY_NAME
ORDER BY avg_yearly_change_per_capita DESC;


-- RATIO AND PER CAPITA ANALYSIS

-- 1. What is the emission-to-GDP ratio for each country by year?
SELECT
    e.COUNTRY_NAME,
    e.YEAR,
    SUM(e.EMISSION) AS total_emission,
    g.VALUE AS gdp_value,
    ROUND(SUM(e.EMISSION) / NULLIF(g.VALUE, 0), 6) AS emission_to_gdp_ratio
FROM emission e
JOIN gdp g
    ON e.COUNTRY_NAME = g.COUNTRY_NAME
    AND e.YEAR = g.YEAR
GROUP BY e.COUNTRY_NAME, e.YEAR, g.VALUE
ORDER BY e.COUNTRY_NAME, e.YEAR;

-- 2. What is the energy consumption per capita for each country over the last decade?
SELECT c.COUNTRY_NAME,
       ROUND(AVG(c.total_consumption / NULLIF(p.population,0)),6) AS avg_consumption_per_capita_last_decade
FROM (
    SELECT COUNTRY_NAME, YEAR, SUM(CONSUMPTION) AS total_consumption
    FROM consumption
    WHERE YEAR BETWEEN (SELECT MAX(YEAR)-9 FROM consumption) AND (SELECT MAX(YEAR) FROM consumption)
    GROUP BY COUNTRY_NAME, YEAR
) c
JOIN (
    SELECT COUNTRY_NAME, YEAR, VALUE AS population
    FROM population
    WHERE YEAR BETWEEN (SELECT MAX(YEAR)-9 FROM consumption) AND (SELECT MAX(YEAR) FROM consumption)
) p ON c.COUNTRY_NAME = p.COUNTRY_NAME AND c.YEAR = p.YEAR
GROUP BY c.COUNTRY_NAME
ORDER BY avg_consumption_per_capita_last_decade DESC;


-- 3. How does energy production per capita vary across countries?
WITH production_totals AS (
    SELECT COUNTRY_NAME, YEAR, SUM(PRODUCTION) AS total_production
    FROM production
    GROUP BY COUNTRY_NAME, YEAR
),
population_totals AS (
    SELECT COUNTRY_NAME, YEAR, SUM(VALUE) AS population
    FROM population
    GROUP BY COUNTRY_NAME, YEAR
)
SELECT 
    p.COUNTRY_NAME,
    p.YEAR,
    p.total_production,
    pop.population,
    ROUND(p.total_production / NULLIF(pop.population, 0), 6) AS production_per_capita
FROM production_totals p
JOIN population_totals pop 
    ON p.COUNTRY_NAME = pop.COUNTRY_NAME 
   AND p.YEAR = pop.YEAR
ORDER BY p.COUNTRY_NAME, p.YEAR;


-- 4. Which countries have the highest energy consumption relative to GDP?
SELECT 
    c.COUNTRY_NAME,
    SUM(c.CONSUMPTION) AS total_consumption,
    SUM(g.VALUE) AS total_gdp,
    ROUND(SUM(c.CONSUMPTION) / NULLIF(SUM(g.VALUE), 0), 6) AS consumption_to_gdp_ratio
FROM consumption c
JOIN gdp g 
    ON c.COUNTRY_NAME = g.COUNTRY_NAME 
   AND c.YEAR = g.YEAR
GROUP BY c.COUNTRY_NAME
ORDER BY consumption_to_gdp_ratio DESC
LIMIT 10;

-- 5. What is the correlation between GDP growth and energy production growth?
WITH gdp_growth AS (
    SELECT
        COUNTRY_NAME,
        YEAR,
        VALUE AS gdp,
        LAG(VALUE) OVER (PARTITION BY COUNTRY_NAME ORDER BY YEAR) AS prev_gdp,
        CASE
            WHEN LAG(VALUE) OVER (PARTITION BY COUNTRY_NAME ORDER BY YEAR) IS NULL THEN NULL
            WHEN LAG(VALUE) OVER (PARTITION BY COUNTRY_NAME ORDER BY YEAR) = 0 THEN NULL
            ELSE (VALUE - LAG(VALUE) OVER (PARTITION BY COUNTRY_NAME ORDER BY YEAR)) / LAG(VALUE) OVER (PARTITION BY COUNTRY_NAME ORDER BY YEAR)
        END AS gdp_growth_rate
    FROM gdp
),
production_growth AS (
    SELECT
        COUNTRY_NAME,
        YEAR,
        SUM(PRODUCTION) AS total_production,
        LAG(SUM(PRODUCTION)) OVER (PARTITION BY COUNTRY_NAME ORDER BY YEAR) AS prev_production,
        CASE
            WHEN LAG(SUM(PRODUCTION)) OVER (PARTITION BY COUNTRY_NAME ORDER BY YEAR) IS NULL THEN NULL
            WHEN LAG(SUM(PRODUCTION)) OVER (PARTITION BY COUNTRY_NAME ORDER BY YEAR) = 0 THEN NULL
            ELSE (SUM(PRODUCTION) - LAG(SUM(PRODUCTION)) OVER (PARTITION BY COUNTRY_NAME ORDER BY YEAR)) / LAG(SUM(PRODUCTION)) OVER (PARTITION BY COUNTRY_NAME ORDER BY YEAR)
        END AS production_growth_rate
    FROM production
    GROUP BY COUNTRY_NAME, YEAR
),
joined_growth AS (
    SELECT
        g.COUNTRY_NAME,
        g.gdp_growth_rate AS x,
        p.production_growth_rate AS y
    FROM gdp_growth g
    JOIN production_growth p
        ON g.COUNTRY_NAME = p.COUNTRY_NAME AND g.YEAR = p.YEAR
    WHERE g.gdp_growth_rate IS NOT NULL AND p.production_growth_rate IS NOT NULL
)
SELECT
    COUNTRY_NAME,
    ROUND(
        (COUNT(*) * SUM(x * y) - SUM(x) * SUM(y)) /
        SQRT(
            (COUNT(*) * SUM(x * x) - POW(SUM(x), 2)) *
            (COUNT(*) * SUM(y * y) - POW(SUM(y), 2))
        )
    , 4) AS correlation_coefficient
FROM joined_growth
GROUP BY COUNTRY_NAME
ORDER BY correlation_coefficient DESC;


-- GLOBAL COMPARISIONS

-- 1. What are the top 10 countries by population and how do their emissions compare?
SELECT  
    p.country_name AS Country,
    round(avg(p.value)) AS population,
    SUM(e.emission) AS total_emission
FROM population AS p  
JOIN emission AS e  
    ON e.country_name = p.country_name AND e.year = p.year  
GROUP BY p.country_name
ORDER BY population DESC  
LIMIT 10;


-- 2. Which countries have improved (reduced) their per capita emissions the most over the last decade?
WITH year_range AS (
    SELECT MAX(year) AS latest_year, MAX(year) - 10 AS decade_start
    FROM emission
),
per_capita_decade AS (
    SELECT 
        e.COUNTRY_NAME,
        e.year,
        AVG(e.per_capita_emission) AS per_capita
    FROM emission e
    JOIN year_range yr
      ON e.year IN (yr.latest_year, yr.decade_start)
    GROUP BY e.COUNTRY_NAME, e.year
)
SELECT 
    p1.COUNTRY_NAME,
    MAX(CASE WHEN p1.year = (SELECT decade_start FROM year_range) THEN p1.per_capita END) AS start_per_capita,
    MAX(CASE WHEN p1.year = (SELECT latest_year FROM year_range) THEN p1.per_capita END) AS latest_per_capita,
    ROUND(
        (MAX(CASE WHEN p1.year = (SELECT decade_start FROM year_range) THEN p1.per_capita END)
       - MAX(CASE WHEN p1.year = (SELECT latest_year FROM year_range) THEN p1.per_capita END)), 2
    ) AS reduction
FROM per_capita_decade p1
GROUP BY p1.COUNTRY_NAME
HAVING reduction > 0
ORDER BY reduction DESC
LIMIT 10;

-- 3. What is the global share (%) of emissions by country?
WITH latest_year AS (
    SELECT MAX(YEAR) AS max_year FROM emission
),
country_emissions AS (
    SELECT 
        COUNTRY_NAME,
        SUM(EMISSION) AS total_emission
    FROM emission, latest_year
    WHERE YEAR = max_year
    GROUP BY COUNTRY_NAME
),
global_emission AS (
    SELECT SUM(total_emission) AS global_total
    FROM country_emissions
)
SELECT
    ce.COUNTRY_NAME,
    ce.total_emission,
    ROUND((ce.total_emission / ge.global_total) * 100, 4) AS emission_share_percentage
FROM country_emissions ce
CROSS JOIN global_emission ge
ORDER BY emission_share_percentage DESC;


-- 4. What is the global average GDP, emission, and population by year?
SELECT
    year_data.YEAR,
    ROUND(AVG(gdp.VALUE), 2) AS avg_gdp,
    ROUND(AVG(em.total_emission), 2) AS avg_emission,
    ROUND(AVG(pop.VALUE), 2) AS avg_population
FROM (
    -- Get all distinct years from the combined datasets
    SELECT YEAR FROM gdp
    UNION
    SELECT YEAR FROM emission
    UNION
    SELECT YEAR FROM population
) AS year_data
LEFT JOIN gdp ON gdp.YEAR = year_data.YEAR
LEFT JOIN (
    SELECT COUNTRY_NAME, YEAR, SUM(EMISSION) AS total_emission
    FROM emission
    GROUP BY COUNTRY_NAME, YEAR
) AS em ON em.YEAR = year_data.YEAR AND em.COUNTRY_NAME = gdp.COUNTRY_NAME
LEFT JOIN population pop ON pop.YEAR = year_data.YEAR AND pop.COUNTRY_NAME = gdp.COUNTRY_NAME
GROUP BY year_data.YEAR
ORDER BY year_data.YEAR;














