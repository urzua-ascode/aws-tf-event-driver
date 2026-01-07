import json
import urllib.parse
import boto3
import os
from datetime import datetime

print('Cargando función...')

s3_client = boto3.client('s3')
dynamodb = boto3.resource('dynamodb')

# Obtenemos el nombre de la tabla desde las variables de entorno de Lambda
TABLE_NAME = os.environ['TABLE_NAME']
table = dynamodb.Table(TABLE_NAME)

def handler(event, context):
    # El evento puede contener múltiples registros (si subes muchos archivos a la vez)
    for record in event['Records']:
        # 1. Obtener información del evento de S3
        bucket_name = record['s3']['bucket']['name']
        # El nombre del archivo puede venir codificado (ej: "foto%20vacaciones.jpg")
        file_key = urllib.parse.unquote_plus(record['s3']['object']['key'], encoding='utf-8')
        
        print(f"Procesando archivo: {file_key} del bucket: {bucket_name}")

        try:
            # 2. Obtener metadatos del objeto desde S3
            response = s3_client.head_object(Bucket=bucket_name, Key=file_key)
            print("Metadatos obtenidos de S3.")

            # Extraer datos interesantes
            file_size = response['ContentLength']
            content_type = response['ContentType']
            upload_time = datetime.now().isoformat()

            # 3. Preparar el ítem para DynamoDB
            item = {
                'image_name': file_key,    # Esta es nuestra Partition Key
                'bucket': bucket_name,
                'size_bytes': file_size,
                'type': content_type,
                'processed_at': upload_time
            }

            # 4. Guardar en DynamoDB
            table.put_item(Item=item)
            print(f"Éxito: Metadatos guardados en la tabla {TABLE_NAME} para {file_key}")

        except Exception as e:
            print(f"Error procesando {file_key}: {e}")
            print(f"Error completo: {json.dumps(record)}")
            raise e
            
    return {
        'statusCode': 200,
        'body': json.dumps('Procesamiento completado')
    }