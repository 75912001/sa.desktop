#!/usr/bin/env bash
set -euo pipefail
set -E

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_ROOT"

SERVER_CONFIG_DIR="${SERVER_CONFIG_DIR:-D:/src/github.com/sa.project/server/config}"
SYNC_CONFIG_FILES=(
	character.yaml
	character.sprite.yaml
	skill.yaml
	common.sprite.yaml
	exp.yaml
	information.yaml
	item.yaml
	item.weapon.yaml
	item.accessory.yaml
	pet.sprite.yaml
	pet.yaml
	enemy.group.yaml
	reward.yaml
	task.yaml
)
SELECTED_CONFIG_FILES=()

print_error() {
	printf '\033[91m%s\033[0m\n' "$1" >&2
}

print_success() {
	printf '\033[92m%s\033[0m\n' "$1"
}

error() {
	print_error "错误: $*"
	exit 1
}

handle_unexpected_error() {
	local line_no="$1"
	local exit_code="$2"
	print_error "错误: 配置同步脚本在第 ${line_no} 行失败, 退出码: ${exit_code}"
	exit "$exit_code"
}

trap 'handle_unexpected_error "$LINENO" "$?"' ERR

require_file() {
	[ -f "$1" ] || error "文件不存在: $1"
}

require_dir() {
	[ -d "$1" ] || error "目录不存在: $1"
}

resolve_config_dir() {
	local input_dir="$1"
	local normalized_dir
	if [ -d "$input_dir" ]; then
		printf '%s\n' "$input_dir"
		return 0
	fi
	if command -v cygpath >/dev/null 2>&1; then
		if normalized_dir="$(cygpath -u "$input_dir" 2>/dev/null)" && [ -d "$normalized_dir" ]; then
			printf '%s\n' "$normalized_dir"
			return 0
		fi
	fi
	printf '%s\n' "$input_dir"
}

is_supported_config_file() {
	local requested_file="$1"
	local supported_file
	for supported_file in "${SYNC_CONFIG_FILES[@]}"; do
		if [ "$requested_file" = "$supported_file" ]; then
			return 0
		fi
	done
	return 1
}

select_config_files() {
	if [ "$#" -eq 0 ]; then
		SELECTED_CONFIG_FILES=("${SYNC_CONFIG_FILES[@]}")
		return 0
	fi

	local requested_file
	for requested_file in "$@"; do
		is_supported_config_file "$requested_file" || error "不支持同步的配置文件: $requested_file"
		SELECTED_CONFIG_FILES+=("$requested_file")
	done
}

sync_server_configs() {
	local server_config_dir
	server_config_dir="$(resolve_config_dir "$SERVER_CONFIG_DIR")"
	require_dir "$server_config_dir"
	require_dir "config"
	select_config_files "$@"

	local config_file
	for config_file in "${SELECTED_CONFIG_FILES[@]}"; do
		require_file "$server_config_dir/$config_file"
	done

	local synced_count=0
	local skipped_count=0
	for config_file in "${SELECTED_CONFIG_FILES[@]}"; do
		if [ -f "config/$config_file" ] && cmp -s "$server_config_dir/$config_file" "config/$config_file"; then
			((skipped_count += 1))
			continue
		fi
		cp -- "$server_config_dir/$config_file" "config/$config_file"
		((synced_count += 1))
	done
	print_success "同步 server/config 到客户端 config 成功: 更新 ${synced_count} 个, 跳过 ${skipped_count} 个."
}

sync_server_configs "$@"
