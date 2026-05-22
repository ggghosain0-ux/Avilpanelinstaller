#!/bin/bash

clear

echo "================================================="
echo "         SKYDO ANVILCRAFT INSTALLER"
echo "================================================="

sleep 2

# Root Check
if [ "$EUID" -ne 0 ]; then
    echo "Please run this script as root!"
    exit 1
fi

# Variables
PANEL_DIR="/var/www/anvilcraft"

# Update system
apt update && apt upgrade -y

# Install dependencies
apt install -y software-properties-common curl wget git unzip \
apache2 mariadb-server redis-server lsb-release ca-certificates apt-transport-https

# Add PHP Repository
add-apt-repository ppa:ondrej/php -y
apt update

# Install PHP 8.2
apt install -y php8.2 php8.2-cli php8.2-common php8.2-gd \
php8.2-mysql php8.2-mbstring php8.2-bcmath php8.2-xml \
php8.2-curl php8.2-zip php8.2-intl libapache2-mod-php8.2

# Install Composer
cd /tmp
curl -sS https://getcomposer.org/installer -o composer-setup.php
php composer-setup.php --install-dir=/usr/local/bin --filename=composer

# Install Node.js 20
curl -fsSL https://deb.nodesource.com/setup_20.x | bash -
apt install -y nodejs

# Enable services
systemctl enable apache2
systemctl enable mariadb
systemctl enable redis-server

systemctl start apache2
systemctl start mariadb
systemctl start redis-server

# Clone panel
mkdir -p /var/www
cd /var/www

git clone https://github.com/cPathz/AnvilCraft-Panel.git anvilcraft

cd $PANEL_DIR

# Install Composer dependencies
composer install --no-dev --optimize-autoloader

# Install Node dependencies
npm install

# Build frontend
npm run build

# Setup environment
cp .env.example .env

# Generate app key
php artisan key:generate

clear

echo "================================================="
echo "      MYSQL DATABASE SETUP REQUIRED"
echo "================================================="
echo ""
echo "Run these commands inside MySQL:"
echo ""
echo "CREATE DATABASE anvilcraft;"
echo "CREATE USER 'anvil'@'127.0.0.1' IDENTIFIED BY 'password';"
echo "GRANT ALL PRIVILEGES ON anvilcraft.* TO 'anvil'@'127.0.0.1';"
echo "FLUSH PRIVILEGES;"
echo "EXIT;"
echo ""

mysql

echo ""
read -p "Press ENTER after database setup..."

# Edit ENV automatically
sed -i 's/DB_DATABASE=.*/DB_DATABASE=anvilcraft/g' .env
sed -i 's/DB_USERNAME=.*/DB_USERNAME=anvil/g' .env
sed -i 's/DB_PASSWORD=.*/DB_PASSWORD=password/g' .env

# Run migrations
php artisan migrate --seed --force

# Permissions
chown -R www-data:www-data $PANEL_DIR
chmod -R 755 storage bootstrap/cache

# Apache configuration
cat > /etc/apache2/sites-available/anvilcraft.conf <<EOF
<VirtualHost *:80>
    ServerAdmin admin@localhost
    DocumentRoot $PANEL_DIR/public

    <Directory $PANEL_DIR/public>
        AllowOverride All
        Require all granted
    </Directory>

    ErrorLog \${APACHE_LOG_DIR}/anvil-error.log
    CustomLog \${APACHE_LOG_DIR}/anvil-access.log combined
</VirtualHost>
EOF

# Enable site
a2enmod rewrite
a2dissite 000-default.conf
a2ensite anvilcraft.conf

# Restart Apache
systemctl restart apache2

clear

echo "================================================="
echo "      ANVILCRAFT PANEL INSTALLED!"
echo "================================================="
echo ""
echo "Panel Directory: $PANEL_DIR"
echo ""
echo "Open your VPS IP in browser."
echo ""
