({
    invoke : function(component, event, helper) {
        var recordId = component.get("v.recordId");
        if (recordId) {
            var url = '/lightning/r/RMA_Device_Detail__c/' + recordId + '/view';
            window.parent.location.href = url;
        }
    }
})