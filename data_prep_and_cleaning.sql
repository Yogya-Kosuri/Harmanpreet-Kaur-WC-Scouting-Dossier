HARMANPREET INNINGS SUMMARY  (Filtering out the balls faced by harman preet kaur and grouing her  scores together)



SELECT
    match_id,
    date,
    match_type,
    event_name,
    stage,
    venue,
    bowling_team AS opposition,
    innings,
    CASE
        WHEN winner = batting_team THEN 'Won'
        WHEN winner = 'No Result' OR winner IS NULL OR winner = '' THEN 'No Result'
        ELSE 'Lost'
    END AS match_result,
    SUM(runs_batter) AS runs,
    SUM(CASE WHEN wides = 0 THEN 1 ELSE 0 END) AS balls_faced,
    ROUND(
        SUM(runs_batter) * 100.0 / NULLIF(SUM(CASE WHEN wides = 0 THEN 1 ELSE 0 END), 0),
        2
    ) AS strike_rate,
    SUM(CASE WHEN runs_batter = 4 THEN 1 ELSE 0 END) AS fours,
    SUM(CASE WHEN runs_batter = 6 THEN 1 ELSE 0 END) AS sixes,
    SUM(CASE WHEN wides = 0 AND runs_batter = 0 THEN 1 ELSE 0 END) AS dot_balls,
    ROUND(
        SUM(CASE WHEN wides = 0 AND runs_batter = 0 THEN 1 ELSE 0 END) * 100.0 / NULLIF(SUM(CASE WHEN wides = 0 THEN 1 ELSE 0 END), 0),
        2
    ) AS dot_pct,
    ROUND(
        SUM(CASE WHEN runs_batter IN (4, 6) THEN 1 ELSE 0 END) * 100.0 / NULLIF(SUM(CASE WHEN wides = 0 THEN 1 ELSE 0 END), 0),
        2
    ) AS boundary_pct,
    MAX(CASE WHEN player_out = 'H Kaur' AND is_wicket = 1 THEN 1 ELSE 0 END) AS is_out,
    COALESCE(
        MAX(CASE WHEN player_out = 'H Kaur' AND is_wicket = 1 THEN wicket_kind END),
        'not out'
    ) AS wicket_kind,
    MAX(CASE WHEN player_out = 'H Kaur' AND is_wicket = 1 AND wicket_kind != 'run out' THEN bowler END) AS dismissed_by,
    SUM(CASE
        WHEN (match_type = 'T20' AND over BETWEEN 1 AND 6) OR (match_type = 'ODI' AND over BETWEEN 1 AND 10)
        THEN runs_batter ELSE 0
    END) AS pp_runs,
    SUM(CASE
        WHEN (match_type = 'T20' AND over BETWEEN 7 AND 15) OR (match_type = 'ODI' AND over BETWEEN 11 AND 40)
        THEN runs_batter ELSE 0
    END) AS mid_runs,
    SUM(CASE
        WHEN (match_type = 'T20' AND over >= 16) OR (match_type = 'ODI' AND over >= 41)
        THEN runs_batter ELSE 0
    END) AS death_runs
FROM deliveries
WHERE batter = 'H Kaur'
GROUP BY
    match_id,
    date,
    match_type,
    event_name,
    stage,
    venue,
    bowling_team,
    innings,
    winner,
    batting_team
ORDER BY date ASC;



HARMAN ENTRY CONTEXT 


WITH harman_entry AS (
    SELECT
        match_id,
        match_type,
        stage,
        MIN(over * 100 + ball) AS entry_ball_order
    FROM deliveries
    WHERE batter = 'H Kaur'
    GROUP BY match_id, match_type, stage
),
team_state_at_entry AS (
    SELECT
        he.match_id,
        he.match_type,
        he.stage,
        CAST(he.entry_ball_order / 100 AS INT) AS entry_over,
        COALESCE(SUM(CASE WHEN (d.over * 100 + d.ball) < he.entry_ball_order THEN d.runs_total ELSE 0 END), 0) AS team_runs_at_entry,
        COALESCE(SUM(CASE WHEN (d.over * 100 + d.ball) < he.entry_ball_order AND d.is_wicket = 1 THEN 1 ELSE 0 END), 0) AS wickets_at_entry
    FROM harman_entry he
    LEFT JOIN deliveries d
        ON he.match_id = d.match_id
       AND d.batting_team = 'India'
    GROUP BY he.match_id, he.match_type, he.stage, he.entry_ball_order
),
harman_match_stats AS (
    SELECT
        match_id,
        SUM(runs_batter) AS runs,
        SUM(CASE WHEN wides = 0 THEN 1 ELSE 0 END) AS balls_faced,
        MAX(CASE WHEN player_out = 'H Kaur' AND is_wicket = 1 THEN 1 ELSE 0 END) AS is_out
    FROM deliveries
    WHERE batter = 'H Kaur'
    GROUP BY match_id
)
SELECT
    t.match_id,
    t.match_type,
    CASE
        WHEN LOWER(t.stage) LIKE '%final%' THEN 'Knockout (SF/Final)'
        ELSE 'Group / League'
    END AS stage_bucket,
    t.entry_over,
    t.team_runs_at_entry,
    t.wickets_at_entry,
    CASE
        WHEN t.wickets_at_entry >= 3 AND t.entry_over <= 10 THEN 'Collapse / Rescue'
        WHEN t.wickets_at_entry <= 2 AND t.team_runs_at_entry >= 50 THEN 'Strong Platform'
        ELSE 'Rebuilding / Standard'
    END AS entry_context,
    h.runs,
    h.balls_faced,
    ROUND(h.runs * 100.0 / NULLIF(h.balls_faced, 0), 2) AS strike_rate,
    h.is_out
FROM team_state_at_entry t
INNER JOIN harman_match_stats h ON t.match_id = h.match_id
ORDER BY t.match_type, t.entry_over ASC;