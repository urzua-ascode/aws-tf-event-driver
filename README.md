# Procesamiento de Archivos Orientado a Eventos en AWS con Terraform

Este proyecto despliega una arquitectura **Serverless** y **Event-Driven** (orientada a eventos) en Amazon Web Services (AWS) utilizando **Terraform** como Infraestructura como Código (IaC).

El sistema automatiza el procesamiento de metadatos de archivos subidos a la nube.

## 📋 Arquitectura

![Diagrama de Arquitectura](./diagram.png)

El flujo de trabajo es el siguiente:

1. **Ingesta (S3)**: Un usuario sube un archivo a un bucket de **Amazon S3**.
2. **Disparador (Event)**: S3 detecta la subida (`s3:ObjectCreated:*`) envia una notificación automática..
3. **Procesamiento (Lambda)**: Una función **AWS Lambda** (escrita en Python) es invocada por el evento.
4. **Persistencia (DynamoDB)**: La función extrae metadatos (nombre, tamaño, tipo, fecha) y los guarda en una tabla **Amazon DynamoDB**.

## 🛠️ Tecnologías Usadas

- **Terraform**: Para definir y aprovisionar la infraestructura.
- **AWS S3**: Almacenamiento de objetos seguro y escalable.
- **AWS Lambda**: Computación sin servidor para ejecutar el código backend.
- **AWS DynamoDB**: Base de datos NoSQL rápida y flexible.
- **Python 3.9**: Lenguaje de programación para la lógica de la Lambda.

## 🚀 Despliegue

Sigue estos pasos para desplegar la infraestructura en tu cuenta de AWS:

### Prerrequisitos

- [Terraform](https://developer.hashicorp.com/terraform/downloads) instalado.
- [AWS CLI](https://aws.amazon.com/cli/) configurado con credenciales válidas (`aws configure`).

### Pasos

1. **Inicializar Terraform**:
    Descarga los proveedores necesarios.

    ```bash
    terraform init
    ```

2. **Verificar el Plan**:
    Revisa los recursos que se crearán.

    ```bash
    terraform plan
    ```

3. **Aplicar la Infraestructura**:
    Despliega los recursos en AWS.

    ```bash
    terraform apply
    ```

    *Escribe `yes` cuando se te solicite confirmación.*

4. **Probar el Sistema**:
    Sube un archivo al bucket creado (el nombre del bucket estará en la salida o en tu consola de AWS) y revisa la tabla de DynamoDB para ver el registro creado.

## 🧹 Limpieza

Para destruir todos los recursos y evitar costos adicionales:

```bash
terraform destroy
```
