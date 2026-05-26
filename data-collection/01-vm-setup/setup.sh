
# nano setup.sh
# chmod +x setup.sh && ./setup.sh

set -e  # Zatrzymaj skrypt przy błędzie

echo "==================================="
echo "Instalacja środowiska Docker"
echo "==================================="

# Tworzenie struktury katalogów (nie wymaga sudo - jesteś w swoim home)
echo "Tworzenie katalogów..."
mkdir -p ~/commute_project/{base_python_image,services}

# Instalacja Dockera (wymaga sudo)
echo "Instalacja Dockera..."
curl -fsSL https://get.docker.com -o get-docker.sh
sudo sh get-docker.sh
rm get-docker.sh

# Dodanie użytkownika ubuntu do grupy docker (żeby nie używać sudo przy docker)
echo "Dodawanie użytkownika do grupy docker..."
sudo usermod -aG docker $USER

# Instalacja crona (wymaga sudo)
echo "Instalacja cron..."
sudo apt update
sudo apt install -y cron

# Uruchomienie i włączenie Dockera (wymaga sudo)
echo "Uruchamianie Docker..."
sudo systemctl daemon-reload
sudo systemctl start docker
sudo systemctl enable docker

# Sprawdzenie czy Docker działa
echo "Sprawdzanie statusu Docker..."
sudo systemctl status docker --no-pager

# Tworzenie Dockerfile dla base image
echo "Tworzenie Dockerfile..."
cat > ~/commute_project/base_python_image/Dockerfile << 'EOF'
FROM python:3.11-slim

ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

WORKDIR /app

COPY requirements.txt .

RUN pip install --no-cache-dir -r requirements.txt

CMD ["python"]
EOF

# Tworzenie requirements.txt
echo "Tworzenie requirements.txt..."
cat > ~/commute_project/base_python_image/requirements.txt << 'EOF'
azure-core==1.37.0
azure-storage-blob==12.27.1
certifi==2025.11.12
cffi==2.0.0
charset-normalizer==3.4.4
cryptography==46.0.3
idna==3.11
isodate==0.7.2
pycparser==2.23
requests==2.32.5
typing_extensions==4.15.0
urllib3==2.6.2
EOF

# Tworzenie docker-compose.yml
echo "Tworzenie docker-compose.yml..."
cat > ~/commute_project/docker-compose.yml << 'EOF'
version: '3.8'

networks:
  commute-network:
    name: commute-network
    driver: bridge

volumes:
  shared-data:
    name: commute-shared-data
  logs:
    name: commute-logs

services:
  python-base:
    build:
      context: ./base_python_image
    image: python-base:1.0
    container_name: python-base-builder
    command: python -c "print('Base image built successfully!')"
    restart: "no"
    networks:
      - commute-network
EOF

# Instalacja Docker Compose (jeśli nie ma)
echo "Sprawdzanie Docker Compose..."
if ! command -v docker-compose &> /dev/null; then
    echo "Instalacja Docker Compose..."
    sudo apt install -y docker-compose-plugin
fi

# Budowanie obrazu (pierwsze uruchomienie może wymagać sudo)
echo "==================================="
echo "Budowanie obrazu Docker..."
echo "==================================="
cd ~/commute_project
sudo docker compose up -d

echo ""
echo "==================================="
echo "✅ INSTALACJA ZAKOŃCZONA!"
echo "==================================="
echo ""
echo "⚠️  WAŻNE: Musisz się wylogować i zalogować ponownie,"
echo "    żeby zmiany w grupie docker zaczęły działać!"
echo ""
echo "Po ponownym zalogowaniu możesz używać docker bez sudo:"
echo "  docker ps"
echo "  docker compose up -d"
echo ""
echo "Aby zalogować się ponownie:"
echo "  exit"
echo ""
