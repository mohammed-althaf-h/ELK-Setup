#!/bin/bash

set -e

ELASTIC_PASSWORD="ElasticLab@123"
KIBANA_PASSWORD="KibanaSystem@123"
ENCRYPTION_KEY="Qf7mK9x2Zp4Lr8Vt6Ws3Yn5Hd0Bj1UaE"

echo "Installing Docker if missing..."

if ! command -v docker &> /dev/null
then
    sudo apt update
    sudo apt install -y docker.io docker-compose
    sudo systemctl enable docker
    sudo systemctl start docker
fi

echo "Setting vm.max_map_count..."

sudo sysctl -w vm.max_map_count=262144

mkdir -p ~/elastic-lab
cd ~/elastic-lab

echo "Creating docker-compose.yml..."

cat <<EOF > docker-compose.yml
version: "3.8"

services:

  elasticsearch:
    image: docker.elastic.co/elasticsearch/elasticsearch:8.12.2
    container_name: elasticsearch
    environment:
      - discovery.type=single-node
      - ELASTIC_PASSWORD=$ELASTIC_PASSWORD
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
      - ELASTICSEARCH_PASSWORD=$KIBANA_PASSWORD
      - xpack.encryptedSavedObjects.encryptionKey=$ENCRYPTION_KEY
    ports:
      - "5601:5601"
    networks:
      - elastic

  fleet-server:
    image: docker.elastic.co/beats/elastic-agent:8.12.2
    container_name: fleet-server
    depends_on:
      - elasticsearch
      - kibana
    environment:
      - FLEET_SERVER_ENABLE=1
      - FLEET_SERVER_ELASTICSEARCH_HOST=http://elasticsearch:9200
      - FLEET_SERVER_SERVICE_TOKEN=\${FLEET_TOKEN}
      - FLEET_SERVER_POLICY_ID=fleet-server-policy
      - ELASTICSEARCH_USERNAME=elastic
      - ELASTICSEARCH_PASSWORD=$ELASTIC_PASSWORD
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

echo "Starting Elasticsearch and Kibana..."

docker-compose up -d elasticsearch kibana

echo "Waiting for Elasticsearch..."

sleep 40

echo "Setting kibana_system password..."

docker exec -it elasticsearch bin/elasticsearch-reset-password -u kibana_system -b -s > kibana_pass.txt

KIBANA_PASSWORD=$(cat kibana_pass.txt | awk '{print $NF}')

echo "Restarting Kibana..."

docker-compose restart kibana

echo "Setup complete!"

echo ""
echo "Access Kibana:"
echo "http://localhost:5601"
echo ""
echo "Elastic login:"
echo "username: elastic"
echo "password: $ELASTIC_PASSWORD"
