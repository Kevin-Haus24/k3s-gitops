# Запускать из папки terraform/infra: source ../env.sh
export TF_VAR_folder_id=$(yc config get folder-id)

# Мой внешний адрес: только с него открыты SSH и Kubernetes API
MY_IP=$(curl -4 -sf -m 10 https://api.ipify.org)
export TF_VAR_admin_cidr="$MY_IP/32"

# Ключи от бакета со state
export AWS_ACCESS_KEY_ID=$(terraform -chdir=../bootstrap output -raw access_key)
export AWS_SECRET_ACCESS_KEY=$(terraform -chdir=../bootstrap output -raw secret_key)

# Токен сервисного аккаунта, до 3 попыток на случай сбоя сети
SA_ID=$(yc iam service-account get terraform --format json | jq -r .id)
for i in 1 2 3; do
  YC_TOKEN=$(yc iam create-token --impersonate-service-account-id "$SA_ID" 2>/dev/null) && break
  echo "Попытка $i не удалась"
done
export YC_TOKEN

# Итог: сообщаем, чего не хватает
if [ -z "$TF_VAR_folder_id" ]; then
  echo "ОШИБКА: не найден ID каталога, проверь yc config"
elif [ -z "$MY_IP" ]; then
  echo "ОШИБКА: не удалось определить внешний IP"
elif [ -z "$AWS_SECRET_ACCESS_KEY" ]; then
  echo "ОШИБКА: нет ключей от бакета, запусти из папки terraform/infra"
elif [ -z "$YC_TOKEN" ]; then
  echo "ОШИБКА: не получен токен сервисного аккаунта"
else
  echo "Доступы готовы, SSH откроется для $MY_IP"
fi
