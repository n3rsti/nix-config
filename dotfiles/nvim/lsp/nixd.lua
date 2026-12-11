local system_root = "/etc/nixos"
local system = ('(builtins.getFlake "%s").nixosConfigurations.%s'):format(
	system_root,
	vim.json.encode(vim.uv.os_gethostname())
)

return {
	settings = {
		nixd = {
			formatting = { command = { "nixfmt" } },
		},
	},
	before_init = function(_, config)
		-- Use system-specific completion only when editing the system flake.
		if not config.root_dir or vim.uv.fs_realpath(config.root_dir) ~= vim.uv.fs_realpath(system_root) then
			return
		end

		local settings = config.settings.nixd
		settings.nixpkgs = { expr = system .. ".pkgs" }
		settings.options = {
			nixos = { expr = system .. ".options" },
			["home-manager"] = { expr = system .. ".options.home-manager.users.type.getSubOptions []" },
		}
	end,
}
