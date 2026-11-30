#!/bin/bash
# ==============================================================================
# 🚀 Instalador Completo - Koffice Pro v2.4 (Ubuntu 26.04 + LB Auto + Watchdog + 10GB + Limpeza Órfãos)
# ==============================================================================

clear
echo "======================================================="
echo "🚀 Instalador Office Xtream (Adaptação para Ubuntu 26.04)"
echo "======================================================="
sleep 2

read -p "🌍 Digite o domínio do painel (ex: painel.brtvs.top): " DOMAIN
read -p "📧 Digite o e-mail do admin (para SSL e Backups): " ADMIN_EMAIL

DB_NAME="officextream"
DB_USER="user_officextream"
DB_PASS="pass_officextream"
ROOT_DB_PASS="root123"

PAINEL_URL="https://github.com/Jeanroot/iptv-officextream-atualizado/releases/download/v1.0/painelofficextream.zip"
SQL_URL="https://github.com/Jeanroot/iptv-officextream-atualizado/releases/download/v1.0/painelofficextream_sql.zip"
WWW_DIR="/var/www/html"
BACKUP_DIR="/var/backups/officextream"

echo "🧹 Passo 0/10: Limpando a instalação antiga..."
systemctl stop apache2 >/dev/null 2>&1
umount -f ${WWW_DIR}/streams >/dev/null 2>&1 || true
rm -rf ${WWW_DIR}/* /usr/share/phpmyadmin ${BACKUP_DIR}
rm -f /usr/local/bin/officextream_backup.sh /usr/local/bin/lb_monitor.php /usr/local/bin/ffmpeg_watchdog.php /usr/local/bin/limpar_orfaos.php /usr/local/bin/limpar_streams_dir.php
rm -f /etc/cron.d/lb_monitor /etc/cron.d/ffmpeg_watchdog
rm -f /etc/apache2/sites-available/${DOMAIN}.conf /etc/apache2/sites-enabled/${DOMAIN}.conf
crontab -r 2>/dev/null

systemctl start mariadb >/dev/null 2>&1
mariadb -u root -e "DROP DATABASE IF EXISTS ${DB_NAME}; DROP USER IF EXISTS '${DB_USER}'@'localhost';" >/dev/null 2>&1
mariadb -u root -p"${ROOT_DB_PASS}" -e "DROP DATABASE IF EXISTS ${DB_NAME}; DROP USER IF EXISTS '${DB_USER}'@'localhost';" >/dev/null 2>&1

export DEBIAN_FRONTEND=noninteractive
rm -f /etc/apt/sources.list.d/*php*.list /etc/apt/sources.list.d/*ondrej*.list /etc/apt/sources.list.d/*sury*.list
apt-get update -y >/dev/null 2>&1
apt-get --fix-broken install -y >/dev/null 2>&1
apt-get install -y curl wget unzip cron python3 apache2 mariadb-server ufw ffmpeg certbot python3-certbot-apache mailutils postfix >/dev/null 2>&1
apt-get install -y php php-cli php-mysql php-curl php-xml php-mbstring php-zip php-gd libapache2-mod-php

INSTALLED_PHP=$(php -r "echo PHP_MAJOR_VERSION.'.'.PHP_MINOR_VERSION;")
PHP_INI="/etc/php/${INSTALLED_PHP}/apache2/php.ini"
if [ ! -f "$PHP_INI" ]; then echo "❌ FATAL ERRO: O PHP não foi instalado corretamente."; exit 1; fi

ufw allow ssh >/dev/null 2>&1 && ufw allow 80/tcp >/dev/null 2>&1 && ufw allow 443/tcp >/dev/null 2>&1 && ufw allow 8080/tcp >/dev/null 2>&1 && ufw --force enable >/dev/null 2>&1
apt-get install -y ipset iptables >/dev/null 2>&1
iptables -A INPUT -p tcp --syn --dport 80 -m connlimit --connlimit-above 50 --connlimit-mask 32 -j REJECT --reject-with tcp-reset
iptables -A INPUT -p tcp --syn --dport 443 -m connlimit --connlimit-above 50 --connlimit-mask 32 -j REJECT --reject-with tcp-reset

sed -i "s/upload_max_filesize = .*/upload_max_filesize = 10G/" $PHP_INI
sed -i "s/post_max_size = .*/post_max_size = 10G/" $PHP_INI
sed -i "s/memory_limit = .*/memory_limit = 2048M/" $PHP_INI
sed -i "s/max_execution_time = .*/max_execution_time = 3600/" $PHP_INI
sed -i "s/max_input_time = .*/max_input_time = 3600/" $PHP_INI
cat <<EOF > /etc/apache2/conf-available/upload-10gb.conf
LimitRequestBody 0
Timeout 3600
EOF
a2enconf upload-10gb >/dev/null 2>&1 && systemctl restart apache2

cd /usr/share/ && rm -rf phpmyadmin
wget -q https://files.phpmyadmin.net/phpMyAdmin/5.2.1/phpMyAdmin-5.2.1-all-languages.zip -O phpmyadmin.zip
unzip -q phpmyadmin.zip && mv phpMyAdmin-5.2.1-all-languages phpmyadmin && rm phpmyadmin.zip
chown -R www-data:www-data phpmyadmin && chmod -R 755 phpmyadmin
cat <<EOF > /etc/apache2/conf-available/phpmyadmin.conf
Alias /phpmyadmin /usr/share/phpmyadmin
<Directory /usr/share/phpmyadmin>
    Options FollowSymLinks
    DirectoryIndex index.php
    AllowOverride All
    Require all granted
    LimitRequestBody 0
</Directory>
EOF
a2enconf phpmyadmin >/dev/null 2>&1 && a2enmod rewrite >/dev/null 2>&1

cat << 'EOF' > /etc/mysql/mariadb.conf.d/99-iptv-tuning.cnf
[mysqld]
max_allowed_packet = 1024M
sql_mode = ""
wait_timeout = 28800
interactive_timeout = 28800
max_connections = 500
max_connect_errors = 100000
bind-address = 127.0.0.1
innodb_buffer_pool_size = 4G
innodb_buffer_pool_instances = 4
innodb_log_file_size = 512M
innodb_flush_log_at_trx_commit = 2
innodb_flush_method = O_DIRECT
table_open_cache = 4096
thread_cache_size = 64
tmp_table_size = 256M
max_heap_table_size = 256M
EOF
systemctl restart mariadb && systemctl enable mariadb >/dev/null 2>&1

mariadb -u root >/dev/null 2>&1 <<EOF
ALTER USER 'root'@'localhost' IDENTIFIED BY '${ROOT_DB_PASS}';
DROP USER IF EXISTS ''@'localhost';
DROP DATABASE IF EXISTS test;
FLUSH PRIVILEGES;
EOF

mariadb -u root -p"${ROOT_DB_PASS}" >/dev/null 2>&1 <<EOF
DROP DATABASE IF EXISTS ${DB_NAME};
CREATE DATABASE ${DB_NAME} CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
DROP USER IF EXISTS '${DB_USER}'@'localhost';
CREATE USER '${DB_USER}'@'localhost' IDENTIFIED BY '${DB_PASS}';
GRANT ALL PRIVILEGES ON ${DB_NAME}.* TO '${DB_USER}'@'localhost';
FLUSH PRIVILEGES;
EOF

wget -q "${SQL_URL}" -O /tmp/officextream_sql.zip
mkdir -p /tmp/sql_ext && rm -rf /tmp/sql_ext/*
if unzip -oq /tmp/officextream_sql.zip -d /tmp/sql_ext >/dev/null 2>&1; then
    SQL_FILE=$(find /tmp/sql_ext -type f -name "*.sql" | head -n 1)
    if [ -n "$SQL_FILE" ]; then mariadb -u root -p"${ROOT_DB_PASS}" ${DB_NAME} < "$SQL_FILE" 2>/dev/null; fi
else
    mariadb -u root -p"${ROOT_DB_PASS}" ${DB_NAME} < /tmp/officextream_sql.zip 2>/dev/null
fi
rm -rf /tmp/sql_ext /tmp/officextream_sql.zip

wget -q "${PAINEL_URL}" -O /tmp/painel.zip
mkdir -p /tmp/painel_ext
unzip -o /tmp/painel.zip -d /tmp/painel_ext >/dev/null 2>&1
shopt -s dotglob
if [ $(ls -1 /tmp/painel_ext | wc -l) -eq 1 ] && [ -d /tmp/painel_ext/*/ ]; then cp -a /tmp/painel_ext/*/* ${WWW_DIR}/; else cp -a /tmp/painel_ext/* ${WWW_DIR}/; fi
shopt -u dotglob
rm -rf /tmp/painel_ext /tmp/painel.zip
chown -R www-data:www-data ${WWW_DIR} && chmod -R 755 ${WWW_DIR}

mkdir -p ${WWW_DIR}/streams && rm -rf ${WWW_DIR}/streams/*
sed -i "\|${WWW_DIR}/streams|d" /etc/fstab
echo "tmpfs ${WWW_DIR}/streams tmpfs defaults,noatime,nosuid,size=8G 0 0" >> /etc/fstab
systemctl daemon-reload >/dev/null 2>&1 && mount -a

VHOST_FILE="/etc/apache2/sites-available/${DOMAIN}.conf"
cat <<EOF > $VHOST_FILE
<VirtualHost *:80>
    ServerName ${DOMAIN}
    DocumentRoot ${WWW_DIR}
    LimitRequestBody 0
    <Directory ${WWW_DIR}>
        AllowOverride All
    </Directory>
</VirtualHost>
EOF
a2dissite 000-default.conf >/dev/null 2>&1 && a2ensite ${DOMAIN}.conf >/dev/null 2>&1
systemctl restart apache2 && systemctl enable apache2 >/dev/null 2>&1
certbot --apache --non-interactive --agree-tos -d ${DOMAIN} -m ${ADMIN_EMAIL} --redirect

mkdir -p ${BACKUP_DIR}
cat << 'EOF' > /usr/local/bin/limpar_orfaos.php
<?php
ini_set('memory_limit', '-1'); set_time_limit(0); date_default_timezone_set('America/Sao_Paulo');
require_once '/var/www/html/config.php'; $pdo = getConexaoAtiva();
$total_vinculados = (int)$pdo->query("SELECT COUNT(*) FROM series_episodes")->fetchColumn();
if ($total_vinculados === 0) exit(0);
$pdo->exec("CREATE TEMPORARY TABLE tmp_eps_ok (id INT PRIMARY KEY) SELECT DISTINCT stream_id AS id FROM series_episodes WHERE stream_id IS NOT NULL AND stream_id > 0");
$ids = $pdo->query("SELECT s.id FROM streams s LEFT JOIN tmp_eps_ok t ON s.id = t.id WHERE s.type = 5 AND t.id IS NULL")->fetchAll(PDO::FETCH_COLUMN);
if (!count($ids)) exit(0);
foreach (array_chunk($ids, 5000) as $lote) { $in = implode(',', array_map('intval', $lote)); $pdo->exec("DELETE FROM streams WHERE type = 5 AND id IN ($in)"); }
$pdo->exec("OPTIMIZE TABLE streams");
?>
EOF
chmod +x /usr/local/bin/limpar_orfaos.php

cat << 'EOF' > /usr/local/bin/limpar_streams_dir.php
<?php
date_default_timezone_set('America/Sao_Paulo');
$dir = '/var/www/html/streams'; $protegidos = ['.', '..', '.htaccess', 'router.php']; $limite = 180; $agora = time();
if (is_dir($dir)) { foreach (scandir($dir) as $item) { if (in_array($item, $protegidos, true)) continue; $caminho = $dir . '/' . $item; if (is_file($caminho) && ($agora - filemtime($caminho)) > $limite) @unlink($caminho); } }
?>
EOF
chmod +x /usr/local/bin/limpar_streams_dir.php

crontab -r 2>/dev/null
(
    echo "*/2 * * * * /usr/bin/php /usr/local/bin/limpar_streams_dir.php >> /var/log/limpar_streams_dir.log 2>&1"
    echo "30 3 * * 0 /usr/bin/php /usr/local/bin/limpar_orfaos.php >> /var/log/limpar_orfaos.log 2>&1"
    echo "0 * * * * /usr/bin/php ${WWW_DIR}/epg_importer.php >/dev/null 2>&1"
    echo "*/5 * * * * /usr/bin/php ${WWW_DIR}/watchdog_cron.php >/dev/null 2>&1"
    echo "0 9 * * * /usr/bin/php ${WWW_DIR}/robo_cobranca.php >/dev/null 2>&1"
    echo "0 4 * * * sync; echo 3 > /proc/sys/vm/drop_caches"
) | crontab -

systemctl restart apache2 mariadb postfix && systemctl enable postfix >/dev/null 2>&1
echo "✅ INSTALAÇÃO OFFICEXTREAM CONCLUÍDA EM https://${DOMAIN}"
