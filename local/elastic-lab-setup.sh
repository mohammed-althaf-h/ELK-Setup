#!/bin/bash

set -e

ELASTIC_PASSWORD="ElasticLab@123"
KIBANA_PASSWORD="KibanaSystem@123"
ENCRYPTION_KEY="Qf7mK9x2Zp4Lr8Vt6Ws3Yn5Hd0Bj1UaE"

echo "Setting vm.max_map_count"
sudo sysctl -w vm.max_map_count=262144

mkdir -p ~/elastic-lab
cd ~/elastic-lab

echo "Creating docker-compose.yml"

cat <<EOF > docker-compose.yml
version: "3.8"

services:

  elasticsearch:
    image: docker.elastic.co/elasticsearch/elasticsearch:8.12.2
    container_name: elasticsearch
    environment:
      - discovery.type=single-node
      - ELASTIC_PASSWORD=${ELASTIC_PASSWORD}
      - xpack.security.enabled=true
      - ES_JAVA_OPTS=-Xms2g -Xmx2g
    ports:
      - "9200:9200"
    volumes:
      - esdata:/usr/share/elasticsearch/data
    networks:
      - elastic

  kibana:
    image: docker.elastic.co/kibana/kibana:8.12.2
    container_name: kibana
    depends_on:
      - elasticsearch
    environment:
      - ELASTICSEARCH_HOSTS=http://elasticsearch:9200
      - ELASTICSEARCH_USERNAME=kibana_system
      - ELASTICSEARCH_PASSWORD=${KIBANA_PASSWORD}
      - xpack.encryptedSavedObjects.encryptionKey=${ENCRYPTION_KEY}
    ports:
      - "5601:5601"
    networks:
      - elastic

  fleet-server:
    image: docker.elastic.co/beats/elastic-agent:8.12.2
    container_name: fleet-server
    depends_on:
      - kibana
    environment:
      - FLEET_SERVER_ENABLE=1
      - FLEET_SERVER_ELASTICSEARCH_HOST=http://elasticsearch:9200
      - ELASTICSEARCH_USERNAME=elastic
      - ELASTICSEARCH_PASSWORD=${ELASTIC_PASSWORD}
      - KIBANA_HOST=http://kibana:5601
    ports:
      - "8220:8220"
    networks:
      - elastic

networks:
  elastic:

volumes:
  esdata:
EOF


echo "Starting Elasticsearch..."

docker-compose up -d elasticsearch

echo "Waiting for Elasticsearch to be ready..."

until curl -s http://localhost:9200 >/dev/null; do
  sleep 5
done

echo "Setting kibana_system password..."

docker exec elasticsearch \
bin/elasticsearch-reset-password -u kibana_system -i "${KIBANA_PASSWORD}"

echo "Starting Kibana..."

docker-compose up -d kibana

echo "Waiting for Kibana..."

sleep 40

echo "Starting Fleet Server..."

docker-compose up -d fleet-server

echo ""
echo "===================================="
echo "Elastic Stack Lab Ready"
echo ""
echo "Kibana: http://localhost:5601"
echo "Fleet:  http://localhost:8220"
echo ""
echo "Login:"
echo "User: elastic"
echo "Pass: ${ELASTIC_PASSWORD}"
echo "===================================="
