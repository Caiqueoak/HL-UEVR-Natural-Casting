-- Named spell recognition: a capture finds the stroke, the classifier names it.
local capture = require("helpers/gesture_capture")
local classifier = require("helpers/gesture_classifier")
local M = {classify=classifier.classify}

function M.new(onTrace)
    return capture.new(classifier.classify,onTrace)
end

return M
