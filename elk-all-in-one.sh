#!/bin/bash
# ELK All-in-One Installer with Apache, Tomcat, MySQL, Metricbeat, Filebeat, APM, and Demo App

set -e

# Update and install prerequisites
apt update && apt install -y wget curl unzip default-jre gnupg apt-transport-https

# Import Elastic GPG key
wget -qO - https://artifacts.elastic.co/GPG-KEY-elasticsearch | apt-key add -

# Add Elastic repo
echo "deb https://artifacts.elastic.co/packages/7.x/apt stable main" > /etc/apt/sources.list.d/elastic-7.x.list
apt update

# Install ELK
apt install -y elasticsearch kibana apm-server

# Enable and start Elasticsearch & Kibana
systemctl enable elasticsearch --now
systemctl enable kibana --now
systemctl enable apm-server --now

# Install Metricbeat & Filebeat
apt install -y metricbeat filebeat

# Enable default Metricbeat and Filebeat modules
metricbeat modules enable system
filebeat modules enable apache mysql tomcat

# Setup and start Metricbeat and Filebeat
metricbeat setup --dashboards
systemctl enable metricbeat --now

filebeat setup --dashboards
systemctl enable filebeat --now

# Install Apache2
apt install -y apache2
systemctl enable apache2 --now

# Install MySQL
DEBIAN_FRONTEND=noninteractive apt install -y mysql-server
systemctl enable mysql --now

# Enable MySQL slow query log
echo -e "[mysqld]\nslow_query_log = 1\nlong_query_time = 2\nslow_query_log_file = /var/log/mysql/slow.log" >> /etc/mysql/mysql.conf.d/mysqld.cnf
touch /var/log/mysql/slow.log
chown mysql:mysql /var/log/mysql/slow.log
systemctl restart mysql

# Install Tomcat
cd /opt && wget https://downloads.apache.org/tomcat/tomcat-9/v9.0.85/bin/apache-tomcat-9.0.85.tar.gz
tar -xzf apache-tomcat-9.0.85.tar.gz
mv apache-tomcat-9.0.85 tomcat9
chmod +x tomcat9/bin/*.sh
tomcat9/bin/startup.sh

# Install Python and Flask demo app
apt install -y python3-pip
pip3 install flask elastic-apm

# Create demo APM Flask app
mkdir -p /opt/demo-apm
cat <<EOF > /opt/demo-apm/app.py
from flask import Flask
from elasticapm.contrib.flask import ElasticAPM

app = Flask(__name__)
app.config['ELASTIC_APM'] = {
    'SERVICE_NAME': 'demo-apm-service',
    'SERVER_URL': 'http://localhost:8200',
}
apm = ElasticAPM(app)

@app.route('/')
def home():
    return "Elastic APM Demo Homepage"

if __name__ == '__main__':
    app.run(port=5000)
EOF

cat <<EOF > /etc/systemd/system/demo-apm.service
[Unit]
Description=Elastic APM Demo Flask App
After=network.target

[Service]
ExecStart=/usr/bin/python3 /opt/demo-apm/app.py
Restart=always
User=root

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reexec
systemctl enable demo-apm --now

echo "✅ All-in-One ELK + Apache + Tomcat + MySQL + Beats + APM + Demo Setup Complete"
echo "🌐 Access Kibana at: http://<your-server-ip>:5601"
