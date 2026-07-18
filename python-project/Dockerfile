FROM python:3.11-alpine

RUN apk add --no-cache curl

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY . .
RUN chmod +x /app/entrypoint.sh /app/alert-webhook.sh

CMD ["/app/entrypoint.sh"]
