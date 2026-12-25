-- Named spell recognition: a capture finds the stroke, the classifier names it.
local capture = require("natural_casting/gestures/spells/capture")
local classifier = require("natural_casting/gestures/spells/classifier")
local M = {classify=classifier.classify}

function M.new(onTrace)
    return capture.new(classifier.classify,onTrace)
end

return M
