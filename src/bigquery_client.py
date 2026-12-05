import os
import logging

import google.auth
from google.auth import impersonated_credentials
from google.cloud import bigquery

PROJECT_ID = "mini-data-platform-507211"
DATASET_ID = "mini_data_platform"

SCOPES = ["https://www.googleapis.com/auth/cloud-platform"]

logger = logging.getLogger(__name__)

def get_bigquery_client():
    service_account = os.getenv("GCP_SERVICE_ACCOUNT")

    if service_account:
        logger.info("Authenticating as service account: %s", service_account)

        source_credentials, _ = google.auth.default(
            scopes=SCOPES
        )

        credentials = impersonated_credentials.Credentials(
            source_credentials=source_credentials,
            target_principal=service_account,
            target_scopes=SCOPES,
            lifetime=3600,
        )

        return bigquery.Client(
            project=PROJECT_ID,
            credentials=credentials,
        )


    return bigquery.Client(project=PROJECT_ID)