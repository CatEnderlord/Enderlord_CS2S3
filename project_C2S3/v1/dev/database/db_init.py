import psycopg2

creds = {
    "dbname": "innovatech",
    "engine": "postgres",
    "host": "10.0.39.241",
    "password": "{DpJV%9&sh_k!a>B+s%wyN_=[YE*",
    "port": 5432,
    "username": "postgres"
}

try:
    conn = psycopg2.connect(
        host=creds["host"],
        database=creds["dbname"],
        user=creds["username"],
        password=creds["password"],
        port=creds["port"]
    )
    conn.autocommit = True
    cur = conn.cursor()
    
    with open("C:/Users/costi/Desktop/Codes/Fonty's File/Fonty's Projects - Semester3/CaseStudy2/project_C2S3/v1/dev/database/01_failed_auth_tracking.sql", 'r') as f:
        sql = f.read()
    cur.execute(sql)
    print("01_failed_auth_tracking.sql executed successfully.")
    
    with open("C:/Users/costi/Desktop/Codes/Fonty's File/Fonty's Projects - Semester3/CaseStudy2/project_C2S3/v1/dev/database/02_seed_data.sql", 'r') as f:
        sql = f.read()
    cur.execute(sql)
    print("02_seed_data.sql executed successfully.")

    cur.close()
    conn.close()
except Exception as e:
    print(f"Error: {e}")
