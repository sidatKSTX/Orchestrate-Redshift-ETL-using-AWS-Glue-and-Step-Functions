import sys
import boto3
import psycopg2
from awsglue.utils import getResolvedOptions

# Get Glue Job arguments
args = getResolvedOptions(sys.argv, ['db', 'user', 'password', 'host', 'port', 'bucket', 'prefix', 'iam_role_arn'])
table_name = 'public.sales'
database = args['db']
user = args['user']
password = args['password']
host = args['host']
port = args['port']
bucket = args['bucket']
prefix = args['prefix']
iam_role_arn = args['iam_role_arn']

# Redshift Connection String
conn_str = f"dbname={database} user={user} password={password} host={host} port={port}"

# Connect to Redshift
print("Connecting to Redshift...")
conn = psycopg2.connect(conn_str)
cur = conn.cursor()

# Create Table if not exists
create_table_sql = """
CREATE TABLE IF NOT EXISTS public.sales (
    salesid INTEGER,
    listid INTEGER,
    sellerid INTEGER,
    buyerid INTEGER,
    eventid INTEGER,
    dateid SMALLINT,
    qtysold SMALLINT,
    pricepaid DECIMAL(8,2),
    commission DECIMAL(8,2),
    saletime TIMESTAMP,
    saledate VARCHAR(10)
) SORTKEY(saledate);
"""
cur.execute(create_table_sql)
conn.commit()
print("Table checked/created.")

# Generate S3 path for all files under the partition (ignores file extensions)
s3_path = f"s3://{bucket}/{prefix}"

# Load Data using COPY command
copy_sql = f"""
COPY public.sales
FROM '{s3_path}'
IAM_ROLE '{iam_role_arn}'
FORMAT AS CSV
DELIMITER '|'
IGNOREHEADER 0;
"""
cur.execute(copy_sql)
conn.commit()

print("Data successfully loaded into Redshift.")

# Close connection
cur.close()
conn.close()
