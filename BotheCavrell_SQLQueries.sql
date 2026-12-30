-- STEP 1: First look at the data
SELECT *
FROM gpu
LIMIT 10;

-- STEP 2: Performance quintiles crossed with resolution cohorts
SELECT
    CASE
        WHEN g.Pixel_Rate_GPixels <= cuts.p20 THEN '1 - Lowest'
        WHEN g.Pixel_Rate_GPixels <= cuts.p40 THEN '2'
        WHEN g.Pixel_Rate_GPixels <= cuts.p60 THEN '3'
        WHEN g.Pixel_Rate_GPixels <= cuts.p80 THEN '4'
        ELSE '5 - Highest'
    END AS performance_quintile,
    SUM(CASE WHEN g.Best_Resolution = '640 x 480'   THEN 1 ELSE 0 END) AS "640x480",
    SUM(CASE WHEN g.Best_Resolution = '800 x 600'   THEN 1 ELSE 0 END) AS "800x600",
    SUM(CASE WHEN g.Best_Resolution = '1024 x 768'  THEN 1 ELSE 0 END) AS "1024x768",
    SUM(CASE WHEN g.Best_Resolution = '1280 x 720'  THEN 1 ELSE 0 END) AS "1280x720",
    SUM(CASE WHEN g.Best_Resolution = '1366 x 720'  THEN 1 ELSE 0 END) AS "1366x720",
    SUM(CASE WHEN g.Best_Resolution = '1366 x 768'  THEN 1 ELSE 0 END) AS "1366x768",
    SUM(CASE WHEN g.Best_Resolution = '1440 x 900'  THEN 1 ELSE 0 END) AS "1440x900",
    SUM(CASE WHEN g.Best_Resolution = '1600 x 900'  THEN 1 ELSE 0 END) AS "1600x900",
    SUM(CASE WHEN g.Best_Resolution = '1600 x 960'  THEN 1 ELSE 0 END) AS "1600x960",
    SUM(CASE WHEN g.Best_Resolution = '1920 x 800'  THEN 1 ELSE 0 END) AS "1920x800",
    SUM(CASE WHEN g.Best_Resolution = '1680 x 1050' THEN 1 ELSE 0 END) AS "1680x1050",
    SUM(CASE WHEN g.Best_Resolution = '1920 x 1080' THEN 1 ELSE 0 END) AS "1920x1080",
    SUM(CASE WHEN g.Best_Resolution = '2560 x 1440' THEN 1 ELSE 0 END) AS "2560x1440",
    SUM(CASE WHEN g.Best_Resolution = '2560 x 1600' THEN 1 ELSE 0 END) AS "2560x1600",
    SUM(CASE WHEN g.Best_Resolution = '5760 x 1080' THEN 1 ELSE 0 END) AS "5760x1080",
    SUM(CASE WHEN g.Best_Resolution = '3840 x 2160' THEN 1 ELSE 0 END) AS "3840x2160",
    SUM(CASE WHEN g.Best_Resolution = '5760 x 1600' THEN 1 ELSE 0 END) AS "5760x1600",
    COUNT(*) AS total_gpus_in_quintile
FROM gpu g
CROSS JOIN (
    SELECT
        (SELECT Pixel_Rate_GPixels FROM gpu WHERE Pixel_Rate_GPixels IS NOT NULL
            ORDER BY Pixel_Rate_GPixels
            LIMIT 1 OFFSET (SELECT CAST(COUNT(*) * 0.2 AS INT) FROM gpu WHERE Pixel_Rate_GPixels IS NOT NULL)) AS p20,
        (SELECT Pixel_Rate_GPixels FROM gpu WHERE Pixel_Rate_GPixels IS NOT NULL
            ORDER BY Pixel_Rate_GPixels
            LIMIT 1 OFFSET (SELECT CAST(COUNT(*) * 0.4 AS INT) FROM gpu WHERE Pixel_Rate_GPixels IS NOT NULL)) AS p40,
        (SELECT Pixel_Rate_GPixels FROM gpu WHERE Pixel_Rate_GPixels IS NOT NULL
            ORDER BY Pixel_Rate_GPixels
            LIMIT 1 OFFSET (SELECT CAST(COUNT(*) * 0.6 AS INT) FROM gpu WHERE Pixel_Rate_GPixels IS NOT NULL)) AS p60,
        (SELECT Pixel_Rate_GPixels FROM gpu WHERE Pixel_Rate_GPixels IS NOT NULL
            ORDER BY Pixel_Rate_GPixels
            LIMIT 1 OFFSET (SELECT CAST(COUNT(*) * 0.8 AS INT) FROM gpu WHERE Pixel_Rate_GPixels IS NOT NULL)) AS p80
) AS cuts
WHERE g.Pixel_Rate_GPixels IS NOT NULL
  AND g.Best_Resolution IS NOT NULL
GROUP BY performance_quintile
ORDER BY performance_quintile;

-- STEP 3: The main story, performance rising with memory
SELECT
    Name,
    Manufacturer,
    Memory_MB,
    Core_Speed_MHz,
    Best_Resolution
FROM gpu
WHERE Memory_MB IS NOT NULL
  AND Core_Speed_MHz IS NOT NULL
  AND Best_Resolution IS NOT NULL
ORDER BY Memory_MB ASC;

-- STEP 4: Brand versus architecture
DROP TABLE IF EXISTS gpu_performance_rank;

CREATE TABLE gpu_performance_rank AS
SELECT
    g.gpu_id,
    g.Manufacturer,
    g.Architecture,
    g.Pixel_Rate_GPixels AS performance,
    (SELECT COUNT(*)
     FROM gpu g2
     WHERE g2.Manufacturer = g.Manufacturer
       AND g2.Pixel_Rate_GPixels IS NOT NULL
       AND (g2.Pixel_Rate_GPixels < g.Pixel_Rate_GPixels
            OR (g2.Pixel_Rate_GPixels = g.Pixel_Rate_GPixels AND g2.gpu_id <= g.gpu_id))
    ) AS manufacturer_rank,
    (SELECT COUNT(*)
     FROM gpu g3
     WHERE g3.Manufacturer = g.Manufacturer
       AND g3.Pixel_Rate_GPixels IS NOT NULL
    ) AS manufacturer_n,
    (SELECT COUNT(*)
     FROM gpu g4
     WHERE g4.Architecture = g.Architecture
       AND g4.Pixel_Rate_GPixels IS NOT NULL
       AND (g4.Pixel_Rate_GPixels < g.Pixel_Rate_GPixels
            OR (g4.Pixel_Rate_GPixels = g.Pixel_Rate_GPixels AND g4.gpu_id <= g.gpu_id))
    ) AS architecture_rank,
    (SELECT COUNT(*)
     FROM gpu g5
     WHERE g5.Architecture = g.Architecture
       AND g5.Pixel_Rate_GPixels IS NOT NULL
    ) AS architecture_n
FROM gpu g
WHERE g.Pixel_Rate_GPixels IS NOT NULL;

-- STEP 4a: by manufacturer (brand)
SELECT
    g.Manufacturer,
    COUNT(*) AS gpu_count,
    ROUND(AVG(g.Pixel_Rate_GPixels), 2) AS avg_performance,
    ROUND(med.median_performance, 2) AS median_performance,
    ROUND(AVG(g.Memory_Bandwidth_GBs), 2) AS avg_memory_bandwidth
FROM gpu g
JOIN (
    SELECT Manufacturer, AVG(performance) AS median_performance
    FROM gpu_performance_rank
    WHERE manufacturer_rank IN ((manufacturer_n + 1) / 2, (manufacturer_n + 2) / 2)
    GROUP BY Manufacturer
) AS med ON med.Manufacturer = g.Manufacturer
WHERE g.Pixel_Rate_GPixels IS NOT NULL
GROUP BY g.Manufacturer
ORDER BY avg_memory_bandwidth DESC;

-- STEP 4b: by architecture
SELECT
    g.Architecture,
    COUNT(*) AS gpu_count,
    ROUND(AVG(g.Pixel_Rate_GPixels), 2) AS avg_performance,
    ROUND(med.median_performance, 2) AS median_performance,
    ROUND(AVG(g.Memory_Bandwidth_GBs), 2) AS avg_memory_bandwidth
FROM gpu g
JOIN (
    SELECT Architecture, AVG(performance) AS median_performance
    FROM gpu_performance_rank
    WHERE architecture_rank IN ((architecture_n + 1) / 2, (architecture_n + 2) / 2)
    GROUP BY Architecture
) AS med ON med.Architecture = g.Architecture
WHERE g.Pixel_Rate_GPixels IS NOT NULL
GROUP BY g.Architecture
HAVING COUNT(*) >= 20
ORDER BY avg_memory_bandwidth DESC;

-- STEP 4c: how much variance does each factor actually explain
SELECT
    COUNT(*) AS n_gpus,
    ROUND(
        (COUNT(*) * SUM(Memory_MB * Pixel_Rate_GPixels) - SUM(Memory_MB) * SUM(Pixel_Rate_GPixels))
        * (COUNT(*) * SUM(Memory_MB * Pixel_Rate_GPixels) - SUM(Memory_MB) * SUM(Pixel_Rate_GPixels))
        /
        ( (COUNT(*) * SUM(Memory_MB * Memory_MB) - SUM(Memory_MB) * SUM(Memory_MB))
          * (COUNT(*) * SUM(Pixel_Rate_GPixels * Pixel_Rate_GPixels) - SUM(Pixel_Rate_GPixels) * SUM(Pixel_Rate_GPixels)) )
    , 4) AS r_squared_memory_vs_performance
FROM gpu
WHERE Memory_MB IS NOT NULL AND Pixel_Rate_GPixels IS NOT NULL;

SELECT
    totals.n_gpus,
    totals.n_architectures,
    ROUND(
        (groups.sum_sq_over_n - (totals.sumY * totals.sumY) / totals.n_gpus)
        /
        (totals.sumY2 - (totals.sumY * totals.sumY) / totals.n_gpus)
    , 4) AS r_squared_architecture_vs_performance
FROM (
    SELECT
        COUNT(*) AS n_gpus,
        SUM(g.Pixel_Rate_GPixels) AS sumY,
        SUM(g.Pixel_Rate_GPixels * g.Pixel_Rate_GPixels) AS sumY2,
        (SELECT COUNT(*) FROM (
            SELECT Architecture FROM gpu
            WHERE Pixel_Rate_GPixels IS NOT NULL AND Architecture IS NOT NULL
            GROUP BY Architecture HAVING COUNT(*) >= 20
        )) AS n_architectures
    FROM gpu g
    WHERE g.Pixel_Rate_GPixels IS NOT NULL
      AND g.Architecture IN (
          SELECT Architecture FROM gpu
          WHERE Pixel_Rate_GPixels IS NOT NULL AND Architecture IS NOT NULL
          GROUP BY Architecture HAVING COUNT(*) >= 20
      )
) AS totals
CROSS JOIN (
    SELECT SUM(arch_sum * arch_sum / arch_n) AS sum_sq_over_n
    FROM (
        SELECT Architecture, COUNT(*) AS arch_n, SUM(Pixel_Rate_GPixels) AS arch_sum
        FROM gpu
        WHERE Pixel_Rate_GPixels IS NOT NULL AND Architecture IS NOT NULL
        GROUP BY Architecture
        HAVING COUNT(*) >= 20
    )
) AS groups;

-- STEP 5a: resolution versus max power draw
SELECT
    Best_Resolution,
    COUNT(*) AS gpu_count,
    ROUND(AVG(Max_Power_Watts), 1) AS avg_max_power_watts
FROM gpu
WHERE Best_Resolution IS NOT NULL
  AND Max_Power_Watts IS NOT NULL
GROUP BY Best_Resolution, Best_Res_Width, Best_Res_Height
ORDER BY Best_Res_Width * Best_Res_Height ASC;

-- STEP 5b: resolution versus memory bandwidth
SELECT
    Best_Resolution,
    COUNT(*) AS gpu_count,
    ROUND(AVG(Memory_Bandwidth_GBs), 1) AS avg_memory_bandwidth_gbs
FROM gpu
WHERE Best_Resolution IS NOT NULL
  AND Memory_Bandwidth_GBs IS NOT NULL
GROUP BY Best_Resolution, Best_Res_Width, Best_Res_Height
ORDER BY Best_Res_Width * Best_Res_Height ASC;

-- STEP 5c: resolution versus L2 cache
SELECT
    Best_Resolution,
    COUNT(*) AS gpu_count,
    ROUND(AVG(L2_Cache_KB), 1) AS avg_l2_cache_kb
FROM gpu
WHERE Best_Resolution IS NOT NULL
  AND L2_Cache_KB IS NOT NULL
GROUP BY Best_Resolution, Best_Res_Width, Best_Res_Height
ORDER BY Best_Res_Width * Best_Res_Height ASC;