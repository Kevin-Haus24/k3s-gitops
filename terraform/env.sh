# Запускать из папки terraform/infra: source ../env.sh
export TF_VAR_folder_id=$(yc config get folder-id)
export AWS_ACCESS_KEY_ID=$(terraform -chdir=../bootstrap output -raw access_key)
export AWS_SECRET_ACCESS_KEY=$(terraform -chdir=../bootstrap output -raw secret_key)

SA_ID=$(yc iam service-account get terraform --format json | jq -r .id)

# yc иногда не успевает получить токен (DeadlineExceeded), поэтому до 3 попыток
for i in 1 2 3; do
  YC_TOKEN=$(yc iam create-token --impersonate-service-account-id "$SA_ID" 2>/dev/null) && break
  echo "Попытка $i не удалась"
done
export YC_TOKEN

[ -n "$YC_TOKEN" ] && echo "Доступы готовы" || echo "Токен не получен"
