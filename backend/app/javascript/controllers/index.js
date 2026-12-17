// Eager-load every controller under controllers/ (pinned in config/importmap.rb).
import { application } from "controllers/application"
import { eagerLoadControllersFrom } from "@hotwired/stimulus-loading"

eagerLoadControllersFrom("controllers", application)
