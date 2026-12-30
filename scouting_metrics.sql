--HARMANPREET SCORES SUMMARY VS PAR:

WITH harman_matches AS (
    SELECT DISTINCT match_id, match_type
    FROM deliveries
    WHERE batter = 'H Kaur'
),
base AS (
    SELECT
        d.match_type,
        CASE WHEN d.batter = 'H Kaur' THEN 'Harmanpreet Kaur' ELSE 'Other Batters' END AS player_group,
        SUM(d.runs_batter) AS runs,
        SUM(CASE WHEN d.wides = 0 THEN 1 ELSE 0 END) AS legal_balls,
        SUM(CASE WHEN d.runs_batter IN (4, 6) THEN 1 ELSE 0 END) AS boundaries,
        SUM(CASE WHEN d.wides = 0 AND d.runs_batter = 0 THEN 1 ELSE 0 END) AS dot_balls,
        SUM(CASE WHEN d.player_out = d.batter AND d.is_wicket = 1 THEN 1 ELSE 0 END) AS dismissals
    FROM deliveries d
    INNER JOIN harman_matches hm ON d.match_id = hm.match_id
    GROUP BY d.match_type, player_group
)
SELECT
    match_type,
    player_group,
    runs,
    legal_balls,
    dismissals,
    ROUND(runs * 100.0 / NULLIF(legal_balls, 0), 2) AS strike_rate,
    ROUND(dot_balls * 100.0 / NULLIF(legal_balls, 0), 2) AS dot_pct,
    ROUND(boundaries * 100.0 / NULLIF(legal_balls, 0), 2) AS boundary_pct,
    ROUND(runs * 1.0 / NULLIF(dismissals, 0), 2) AS average
FROM base
ORDER BY match_type, player_group;



--HARMANPREET PHASE TEMPO:

SELECT
    match_type,
    CASE
        WHEN match_type = 'T20' AND over BETWEEN 1 AND 6 THEN '1. Powerplay (1-6)'
        WHEN match_type = 'T20' AND over BETWEEN 7 AND 15 THEN '2. Middle (7-15)'
        WHEN match_type = 'T20' AND over >= 16 THEN '3. Death (16-20)'
        WHEN match_type = 'ODI' AND over BETWEEN 1 AND 10 THEN '1. Powerplay (1-10)'
        WHEN match_type = 'ODI' AND over BETWEEN 11 AND 40 THEN '2. Middle (11-40)'
        WHEN match_type = 'ODI' AND over >= 41 THEN '3. Death (41-50)'
    END AS match_phase,
    SUM(runs_batter) AS runs,
    SUM(CASE WHEN wides = 0 THEN 1 ELSE 0 END) AS legal_balls,
    SUM(CASE WHEN player_out = 'H Kaur' AND is_wicket = 1 THEN 1 ELSE 0 END) AS dismissals,
    ROUND(SUM(runs_batter) * 100.0 / NULLIF(SUM(CASE WHEN wides = 0 THEN 1 ELSE 0 END), 0), 2) AS strike_rate,
    ROUND(SUM(CASE WHEN wides = 0 AND runs_batter = 0 THEN 1 ELSE 0 END) * 100.0 / NULLIF(SUM(CASE WHEN wides = 0 THEN 1 ELSE 0 END), 0), 2) AS dot_pct,
    ROUND(SUM(CASE WHEN runs_batter IN (4, 6) THEN 1 ELSE 0 END) * 100.0 / NULLIF(SUM(CASE WHEN wides = 0 THEN 1 ELSE 0 END), 0), 2) AS boundary_pct
FROM deliveries
WHERE batter = 'H Kaur'
GROUP BY match_type, match_phase
ORDER BY match_type, match_phase;



--HARMANPREET DOT BALL REACTION:

WITH legal_balls AS (
    SELECT
        match_id,
        match_type,
        over,
        ball,
        runs_batter,
        CASE WHEN player_out = 'H Kaur' AND is_wicket = 1 THEN 1 ELSE 0 END AS is_dismissed,
        CASE WHEN runs_batter = 0 THEN 1 ELSE 0 END AS is_dot
    FROM deliveries
    WHERE batter = 'H Kaur'
      AND wides = 0
),
with_lags AS (
    SELECT
        match_id,
        match_type,
        runs_batter,
        is_dismissed,
        LAG(is_dot, 1, 0) OVER (PARTITION BY match_id ORDER BY over, ball) AS prev_1_dot,
        LAG(is_dot, 2, 0) OVER (PARTITION BY match_id ORDER BY over, ball) AS prev_2_dot,
        LAG(is_dot, 3, 0) OVER (PARTITION BY match_id ORDER BY over, ball) AS prev_3_dot
    FROM legal_balls
),
categorized AS (
    SELECT
        match_type,
        CASE
            WHEN prev_1_dot = 1 AND prev_2_dot = 1 AND prev_3_dot = 1 THEN 'After 3+ Consecutive Dots'
            WHEN prev_1_dot = 1 AND prev_2_dot = 1 THEN 'After Exactly 2 Dots'
            ELSE 'Normal (0 or 1 Prev Dot)'
        END AS pressure_state,
        CASE
            WHEN is_dismissed = 1 THEN 'Wicket'
            WHEN runs_batter IN (4, 6) THEN 'Boundary (4/6)'
            WHEN runs_batter BETWEEN 1 AND 3 THEN 'Rotation (1-3)'
            ELSE 'Dot Ball'
        END AS next_ball_outcome
    FROM with_lags
)
SELECT
    match_type,
    pressure_state,
    next_ball_outcome,
    COUNT(*) AS ball_count,
    ROUND(
        COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (PARTITION BY match_type, pressure_state),
        2
    ) AS outcome_pct
FROM categorized
GROUP BY match_type, pressure_state, next_ball_outcome
ORDER BY match_type, pressure_state, next_ball_outcome;

