-- Runs once, on the first start with an empty volume.
-- The app user gets read access to the diagnostic schemas.
GRANT SELECT ON performance_schema.* TO 'polygon'@'%';
GRANT PROCESS ON *.* TO 'polygon'@'%';
-- Lets `bin/poly db reset` recreate the database as the app user.
GRANT ALL PRIVILEGES ON polygon.* TO 'polygon'@'%';
