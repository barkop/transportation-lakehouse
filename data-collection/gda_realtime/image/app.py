
import os
import time
import gzip
import json
import requests
from azure.storage.blob import ContainerClient
from datetime import datetime, timedelta, timezone


CITY = "gda"
TABLE = "realtime"
BATCH_SIZE = 3
REQUEST_INTERVAL = 20

CONTAINER_SAS_URL = os.getenv("CONTAINER_SAS_URL")

REALTIME_API_URL = f"https://ckan2.multimediagdansk.pl/gpsPositions?v=2"

container_client = ContainerClient.from_container_url(CONTAINER_SAS_URL)

i = 1 
batch = []

while True:
#for z in  range (8):
    now = datetime.now(timezone.utc)
    later = now + timedelta(seconds=REQUEST_INTERVAL)
    try:
        response = requests.get(REALTIME_API_URL)
        result = response.json()

        last_update = result.get('lastUpdate')
        result = result.get('vehicles', [])

        timestamp = int(now.timestamp() * 1000)
        for record in result:
            record["last_update"] = last_update
            record["api_request_time_unix_ms"] = timestamp

        batch.extend(result)

        # jeżeli osiągam zakładany batch size wrzucam dane na ADLS (batchami ograniczam ilość operacji na ADLS)
        if i >= BATCH_SIZE:
            ndjson_data = "\n".join([json.dumps(record) for record in batch])
            compressed_data = gzip.compress(ndjson_data.encode('utf-8'))

            ingestion_time = datetime.now(timezone.utc)
            ingestion_date = ingestion_time.strftime("%Y-%m-%d")
            blob_name = f"commute_data/ingestion_date={ingestion_date}/table={TABLE}/city={CITY}/{timestamp}.ndjson.gz" 
            
            blob_client = container_client.get_blob_client(blob_name)
            blob_client.upload_blob(
                data=compressed_data,
                overwrite=True
            )

            # zeruję licznik, czyszczę batch
            i = 0
            batch = []
        i += 1
    except:
        pass
    
    while datetime.now(timezone.utc) < later:
        time.sleep(2)


