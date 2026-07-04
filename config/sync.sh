#!/usr/bin/env bash
set -euo pipefail
set -E

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT_ROOT"

SERVER_CONFIG_DIR="${SERVER_CONFIG_DIR:-D:/src/github.com/sa.project/server/config}"
SYNC_CONFIG_FILES=(
	character.yaml
	enemy.group.yaml
	exp.yaml
	pet.skill.yaml
	pet.yaml
)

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

sync_server_configs() {
	local server_config_dir
	server_config_dir="$(resolve_config_dir "$SERVER_CONFIG_DIR")"
	require_dir "$server_config_dir"
	require_dir "config"

	local config_file
	for config_file in "${SYNC_CONFIG_FILES[@]}"; do
		require_file "$server_config_dir/$config_file"
		cp "$server_config_dir/$config_file" "config/$config_file"
	done
	print_success "同步 server/config 到客户端 config 成功."
}

sync_server_configs
