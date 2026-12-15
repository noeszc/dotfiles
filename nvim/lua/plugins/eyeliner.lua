return {
  "jinh0/eyeliner.nvim",
  -- lazy load only when you start navigating horizontally
  keys = { "f", "F", "t", "T" },
  config = function()
    require("eyeliner").setup {
      highlight_on_key = true, -- only show highlights after pressing f/F/t/T
      match = "[%w]",          -- match alphanumeric characters
    }
  end,
}
