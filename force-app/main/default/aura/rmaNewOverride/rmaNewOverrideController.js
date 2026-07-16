({
    doInit: function(component, event, helper) {
        component.set("v.showModal", true);
    },

    handleCancel: function(component, event, helper) {
        component.set("v.showModal", false);
        var navEvt = $A.get("e.force:navigateToObjectHome");
        navEvt.setParams({ "scope": "RMA_Device_Detail__c" });
        navEvt.fire();
    }
})