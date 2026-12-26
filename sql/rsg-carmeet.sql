-- Tables of rsg-carmeet. They are also made automatically when the resource starts (Config.AutoDatabase).
CREATE TABLE IF NOT EXISTS rsg_carmeet_members (
    citizenid VARCHAR(20) NOT NULL PRIMARY KEY,
    name VARCHAR(60) NOT NULL,
    joined INT UNSIGNED NOT NULL,
    points INT UNSIGNED NOT NULL DEFAULT 0,
    day INT UNSIGNED NOT NULL DEFAULT 0,
    day_points INT UNSIGNED NOT NULL DEFAULT 0,
    wins INT UNSIGNED NOT NULL DEFAULT 0,
    h2h INT UNSIGNED NOT NULL DEFAULT 0,
    dash INT UNSIGNED NOT NULL DEFAULT 0,
    best INT UNSIGNED NOT NULL DEFAULT 0,
    best_vehicle INT UNSIGNED NOT NULL DEFAULT 0,
    KEY best (best),
    KEY points (points)
);

CREATE TABLE IF NOT EXISTS rsg_carmeet_winners (
    id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    citizenid VARCHAR(20) NOT NULL,
    name VARCHAR(60) NOT NULL,
    vehicle VARCHAR(60) NOT NULL,
    votes INT UNSIGNED NOT NULL,
    prize INT UNSIGNED NOT NULL DEFAULT 0,
    created INT UNSIGNED NOT NULL,
    KEY citizenid (citizenid, prize, created)
);
