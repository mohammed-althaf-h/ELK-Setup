
set -e

ELASTIC_PASSWORD="ElasticLab@123"
ENCRYPTION_KEY="Qf7mK9x2Zp4Lr8Vt6Ws3Yn5Hd0Bj1UaE"

LAB_DIR="$HOME/elastic-lab"

echo "================================="
echo "Elastic Stack Local Lab Setup"
echo "================================="

mkdir -p $LAB_DIR
cd $LAB_DIR

echo "Setting kernel parameter..."
sudo sysctl -w vm.max_map_count=262144 >/dev/null

echo "Creating docker-compose.yml..."

cat > docker-compose.yml <<'EOF'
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

volumes:
  esdata:
EOF

echo "Cleaning old containers..."

docker-compose down --remove-orphans 2>/dev/null || true
docker rm -f elasticsearch kibana 2>/dev/null || true

echo "Starting Elasticsearch..."

docker-compose up -d elasticsearch

echo "Waiting for Elasticsearch to start..."

until curl -s -u elastic:$ELASTIC_PASSWORD http://localhost:9200 >/dev/null
do
  echo "Waiting..."
  sleep 5
done

echo "Elasticsearch is ready."

echo "Generating kibana_system password..."

KIBANA_PASSWORD=$(docker exec elasticsearch \
bin/elasticsearch-reset-password -u kibana_system -b | grep "New value" | awk '{print $3}')
echo "Password generated."

echo "Creating .env file..."

cat > .env <<EOF
ELASTIC_PASSWORD=$ELASTIC_PASSWORD
KIBANA_PASSWORD=$KIBANA_PASSWORD
ENCRYPTION_KEY=$ENCRYPTION_KEY
EOF

echo "Starting Kibana..."

docker-compose up -d kibana

echo "Waiting for Kibana..."

sleep 20

echo ""
echo "================================="
echo "Elastic Stack Ready"
echo "================================="
echo ""
echo "Kibana:"
echo "http://localhost:5601"
echo ""
echo "Elastic login:"
echo "username: elastic"
echo "password: $ELASTIC_PASSWORD"
echo ""
echo "kibana_system password saved in:"
echo "$LAB_DIR/.env"
echo ""








