import psycopg2

conn = psycopg2.connect(dbname='innovatech', user='postgres', password='{DpJV%9&sh_k!a>B+s%wyN_=[YE*', host='dev-db.cc32gw8ksrdp.us-east-1.rds.amazonaws.com', port='5432')
conn.autocommit = True
cur = conn.cursor()
with open('dev/database/01_failed_auth_tracking.sql', 'r') as f:
    sql = f.read()
cur.execute(sql)
print('Database schema created successfully.')
conn.close()
