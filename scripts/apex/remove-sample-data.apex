// Removes the fictional sample data created by load-sample-data.apex.
// Deleting a lead also deletes its tasks.
delete [SELECT Id FROM Lead WHERE Company = 'Fictional Sample Data'];
delete [SELECT Id FROM Agent__c WHERE Name LIKE 'Sample Agent%'];
