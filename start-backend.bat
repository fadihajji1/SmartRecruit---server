@echo off
cd /d "%~dp0"
if exist .env for /f "usebackq eol=# tokens=1,* delims==" %%A in (".env") do if not "%%B"=="" set "%%A=%%B"
set POSTGRES_PASSWORD=postgres
set JWT_SECRET=replace_with_a_generated_random_secret
set JWT_ISSUER=smartrecruit-identity
if not defined ADMIN_EMAIL set ADMIN_EMAIL=admin@gmail.com
if not defined ADMIN_PASSWORD set ADMIN_PASSWORD=admin123
set MINIO_ROOT_USER=smartrecruitMinio
set MINIO_ROOT_PASSWORD=SmartRecruitLocalMinio_2026
set MINIO_BUCKET=smartrecruit-private
set MINIO_CV_BUCKET=smartrecruit-cvs
set DOMAIN_EVENTS_TOPIC=smartrecruit.domain-events
if defined JAVA_HOME set "PATH=%JAVA_HOME%\bin;%PATH%"

cd services\identity-service
start /B java -jar target\identity-service-0.0.1-SNAPSHOT.jar
cd ..\candidate-ai-service
start /B java -jar target\candidate-ai-service-0.0.1-SNAPSHOT.jar
cd ..\subscription-service
start /B java -jar target\subscription-service-0.0.1-SNAPSHOT.jar
cd ..\notification-service
start /B java -jar target\notification-service-0.0.1-SNAPSHOT.jar
cd ..\analytics-service
start /B java -jar target\analytics-service-0.0.1-SNAPSHOT.jar
cd ..\recruitment-service
start /B java -jar target\recruitment-service-0.0.1-SNAPSHOT.jar
cd ..\interview-service
start /B java -jar target\interview-service-0.0.1-SNAPSHOT.jar
cd ..\api-gateway
start /B java -jar target\api-gateway-0.0.1-SNAPSHOT.jar
