trigger TaskTrigger on Task(after insert) {
    TaskTriggerHandler.afterInsert(Trigger.new);
}
