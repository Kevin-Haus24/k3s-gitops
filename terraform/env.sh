# Запускать из папки terraform/infra: source ../env.sh
export TF_VAR_folder_id=$(yc config get folder-id)

# Мои внешние адреса: только с них открыты SSH и Kubernetes API.
# VPN пускает российские сайты напрямую, поэтому адресов два:
# ipify видит адрес VPN, ip.nic.ru видит домашний.
IP_RE='[0-9]{1,3}(\.[0-9]{1,3}){3}'
VPN_IP=$(curl -4 -sf -m 10 https://api.ipify.org | grep -oE "$IP_RE" | head -1)
HOME_IP=$(curl -4 -sfL -m 10 https://ip.nic.ru | grep -oE "$IP_RE" | head -1)
export TF_VAR_admin_cidrs="[\"$VPN_IP/32\", \"$HOME_IP/32\"]"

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
elif [ -z "$VPN_IP" ] || [ -z "$HOME_IP" ]; then
  echo "ОШИБКА: не удалось определить внешние IP"
elif [ -z "$AWS_SECRET_ACCESS_KEY" ]; then
  echo "ОШИБКА: нет ключей от бакета, запусти из папки terraform/infra"
elif [ -z "$YC_TOKEN" ]; then
  echo "ОШИБКА: не получен токен сервисного аккаунта"
else
  echo "Доступы готовы, SSH откроется для $VPN_IP и $HOME_IP"
fi
