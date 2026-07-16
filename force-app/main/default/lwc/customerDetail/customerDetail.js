import { LightningElement, api, track, wire } from 'lwc';
import { NavigationMixin, CurrentPageReference } from 'lightning/navigation';
import getCustomerDetailData from '@salesforce/apex/PartnerPortalController.getCustomerDetailData';
import createContact from '@salesforce/apex/PartnerPortalController.createContact';
import createServer from '@salesforce/apex/PartnerPortalController.createServer';
import assignDevices from '@salesforce/apex/PartnerPortalController.assignDevices';
import getUnassignedDevices from '@salesforce/apex/PartnerPortalDeviceController.getUnassignedDevices';
import validateServerMachineCode from '@salesforce/apex/PartnerPortalDeviceController.validateServerMachineCode';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { refreshApex } from '@salesforce/apex';
import { getPicklistValues, getObjectInfo } from 'lightning/uiObjectInfoApi';
import SERVER_OBJECT from '@salesforce/schema/Server__c';
import OS_FIELD from '@salesforce/schema/Server__c.OperatingSystem__c';
import ENV_FIELD from '@salesforce/schema/Server__c.ServerEnvironment__c';

import cmTotalServerIcon from '@salesforce/resourceUrl/cmTotalServerIcon';
import activelicenses_icon from '@salesforce/resourceUrl/activelicenses_icon';
import cmOpenTicketIcon from '@salesforce/resourceUrl/cmOpenTicketIcon';
import resolvedCase from '@salesforce/resourceUrl/resolvedCase';
import customerBuildingIcon from '@salesforce/resourceUrl/customerBuildingIcon';
import customerLocationIcon from '@salesforce/resourceUrl/customerLocationIcon';
import customerUserIcon from '@salesforce/resourceUrl/customerUserIcon';
import customerCallIcon from '@salesforce/resourceUrl/customerCallIcon';
import customerEmailIcon from '@salesforce/resourceUrl/customerEmailIcon';
import addIcon from '@salesforce/resourceUrl/addIcon';
import licenseModalKeyIcon from '@salesforce/resourceUrl/licenseModalKeyIcon';
import licenseModalCalendarIcon from '@salesforce/resourceUrl/licenseModalCalendarIcon';
import licenseModalPulseIcon from '@salesforce/resourceUrl/licenseModalPulseIcon';

const OS_LABELS = {
    '1': 'Windows Server 2022',
    '2': 'Windows Server 2019',
    '3': 'Windows Server 2016',
    '9': 'Windows 10',
    '10': 'Windows 11',
    '11': 'Windows Server 2025'
};

const ENV_LABELS = {
    '0': 'Staging',
    '1': 'Production',
    '2': 'Development',
    '3': 'Testing'
};

export default class CustomerDetail extends NavigationMixin(LightningElement) {
    cmTotalServerIcon = cmTotalServerIcon;
    activelicenses_icon = activelicenses_icon;
    cmOpenTicketIcon = cmOpenTicketIcon;
    resolvedCase = resolvedCase;
    customerBuildingIcon = customerBuildingIcon;
    customerLocationIcon = customerLocationIcon;
    customerUserIcon = customerUserIcon;
    customerCallIcon = customerCallIcon;
    customerEmailIcon = customerEmailIcon;
    addIcon = addIcon;
    licenseModalKeyIcon = licenseModalKeyIcon;
    licenseModalCalendarIcon = licenseModalCalendarIcon;
    licenseModalPulseIcon = licenseModalPulseIcon;

    _recordId;

    @api
    get recordId() {
        return this._recordId;
    }
    set recordId(value) {
        this._recordId = value;
        if (value) {
            this.loadCustomerDetail();
        }
    }

    @track activeTab = 'details';
    @track isLoading = true;
    @track successMessage = '';
    @track errorMessage = '';
    @track isContactModalOpen = false;

    // Contact modal inputs
    @track contactName = '';
    @track contactEmail = '';
    @track contactRole = '';
    @track contactPhone = '';
    @track modalErrors = {};

    @track isServerModalOpen = false;
    @track isServerSaving = false; // Separate flag so global loader doesn't hide the modal
    @track isDeviceModalOpen = false;
    @track isServerDetailModalOpen = false;
    @track selectedServer = {};

    // Server modal inputs
    @track serverName = '';
    @track serverMachineCode = '';
    @track serverDescription = '';
    @track serverOS = '';
    @track serverEnv = '';
    @track isServerActive = true;
    @track serverModalErrors = {};

    // Device modal inputs
    @track selectedDeviceId = '';
    @track unassignedDevices = [];
    @track deviceModalErrors = {};

    wiredUnassignedDevicesResult;

    @track customer = {};
    @track contacts = [];
    @track servers = [];
    @track licenses = [];
    @track devices = [];
    @track cases = [];

    @wire(getUnassignedDevices)
    wiredUnassignedDevices(result) {
        this.wiredUnassignedDevicesResult = result;
        if (result.data) {
            this.unassignedDevices = result.data;
        } else if (result.error) {
            console.error('Error loading unassigned devices:', result.error);
        }
    }

    get deviceOptions() {
        if (!this.unassignedDevices) return [];
        return this.unassignedDevices.map(d => ({ 
            label: d.serial ? `${d.type} (${d.serial})` : (d.type || d.name || d.id), 
            value: d.id 
        }));
    }

    @track osOptions = [];
    @track envOptions = [];

    @wire(getObjectInfo, { objectApiName: SERVER_OBJECT })
    serverObjectInfo;

    @wire(getPicklistValues, { recordTypeId: '$serverObjectInfo.data.defaultRecordTypeId', fieldApiName: OS_FIELD })
    wiredOSValues({ error, data }) {
        if (data) {
            this.osOptions = data.values.map(opt => ({
                label: OS_LABELS[opt.value] || opt.label,
                value: opt.value
            }));
            this.computeServerLabels();
        } else if (error) {
            console.error('Error fetching OS picklist:', error);
        }
    }

    @wire(getPicklistValues, { recordTypeId: '$serverObjectInfo.data.defaultRecordTypeId', fieldApiName: ENV_FIELD })
    wiredEnvValues({ error, data }) {
        if (data) {
            this.envOptions = data.values.map(opt => ({
                label: ENV_LABELS[opt.value] || opt.label,
                value: opt.value
            }));
            this.computeServerLabels();
        } else if (error) {
            console.error('Error fetching Env picklist:', error);
        }
    }

    @wire(CurrentPageReference)
    getStateParameters(pageRef) {
        if (pageRef && pageRef.state) {
            if (pageRef.state.id) {
                this.recordId = pageRef.state.id;
            }
            if (pageRef.state.c__tab) {
                this.activeTab = pageRef.state.c__tab;
            }
        } else {
            if (!this.recordId) {
                this.isLoading = false;
            }
        }
    }

    getOSLabel(val) {
        if (!val || !this.osOptions || this.osOptions.length === 0) return '';
        const found = this.osOptions.find(opt => String(opt.value) === String(val));
        return found ? found.label : '';
    }

    getEnvLabel(val) {
        if (!val || !this.envOptions || this.envOptions.length === 0) return '';
        const found = this.envOptions.find(opt => String(opt.value) === String(val));
        return found ? found.label : '';
    }

    computeServerLabels() {
        if (this.servers && this.servers.length > 0) {
            this.servers = this.servers.map(s => {
                let badge = 'status-badge-active';
                const status = (s.status || '').toLowerCase();
                if (status === 'approved' || status === 'active') {
                    badge = 'status-badge-active';
                } else if (status === 'pending review' || status === 'pending') {
                    badge = 'status-badge-pending';
                } else if (status === 'rejected' || status === 'inactive') {
                    badge = 'status-badge-inactive';
                }
                return {
                    ...s,
                    osLabel: this.getOSLabel(s.operatingSystem) || 'Unassigned OS',
                    envLabel: this.getEnvLabel(s.serverEnvironment) || 'Unassigned Environment',
                    badgeClass: badge
                };
            });
        }
    }

    // successMsg is optional — if provided it is shown after the reload finishes
    // so the banner is always visible to the user (not hidden behind the page loader)
    loadCustomerDetail(successMsg = '') {
        this.isLoading = true;
        getCustomerDetailData({ accountId: this.recordId })
            .then(data => {
                if (data) {
                    this.customer = data.customer;
                    this.contacts = data.contacts;
                    this.servers = data.servers || [];
                    this.computeServerLabels();
                    this.licenses = data.licenses;
                    this.devices = data.devices;
                    
                    // Map cases to dynamic priority labels and classes
                    this.cases = (data.cases || []).map(c => {
                        let p = c.priority || 'Medium';
                        
                        const num = parseInt(p, 10);
                        if (!isNaN(num)) {
                            if (num >= 1 && num <= 3) p = 'Low';
                            else if (num >= 4 && num <= 6) p = 'Medium';
                            else if (num >= 7 && num <= 10) p = 'High';
                        }
                        
                        const priorityLower = p.toLowerCase();
                        let badgeClass = 'priority-badge priority-medium';
                        if (priorityLower === 'high' || priorityLower === 'critical') {
                            badgeClass = 'priority-badge priority-high';
                        } else if (priorityLower === 'low') {
                            badgeClass = 'priority-badge priority-low';
                        }
                        
                        return {
                            ...c,
                            priority: p,
                            priorityClass: badgeClass
                        };
                    });
                }
            })
            .catch(error => {
                console.error('Error fetching customer detail data:', error);
            })
            .finally(() => {
                this.isLoading = false;
                // Show the success banner after the page is visible again
                if (successMsg) {
                    this.successMessage = successMsg;
                    this.errorMessage = '';
                    this.clearMessagesAfterDelay();
                }
            });
    }

    handleBack() {
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Customer_Management__c'
            }
        });
    }

    handleTabClick(event) {
        this.activeTab = event.target.dataset.tab;
    }

    get isDetailsActive() { return this.activeTab === 'details'; }

    get statusClass() {
        const status = (this.customer.status || '').toLowerCase();
        if (status === 'approved' || status === 'active') {
            return 'status-badge-inline status-approved slds-m-bottom_xx-small';
        } else if (status === 'pending' || status === 'pending review') {
            return 'status-badge-inline status-pending slds-m-bottom_xx-small';
        } else if (status === 'rejected') {
            return 'status-badge-inline status-rejected slds-m-bottom_xx-small';
        }
        return 'status-badge-inline status-approved slds-m-bottom_xx-small';
    }

    get isApproved() {
        const status = (this.customer.status || '').toLowerCase();
        return status === 'approved' || status === 'active';
    }

    get isActive() {
        const status = (this.customer.status || '').toLowerCase();
        return status === 'approved' || status === 'active';
    }
    get isContactsActive() { return this.activeTab === 'contacts'; }
    get isServersActive() { return this.activeTab === 'servers'; }
    get isLicensesActive() { return this.activeTab === 'licenses'; }
    get isDevicesActive() { return this.activeTab === 'devices'; }
    get isCasesActive() { return this.activeTab === 'cases'; }

    get selectedServerLicenses() {
        if (!this.selectedServer || !this.selectedServer.id || !this.licenses) {
            return [];
        }
        return this.licenses.filter(lic => lic.serverId === this.selectedServer.id);
    }

    get selectedServerLicensesCount() {
        return this.selectedServerLicenses.length;
    }

    get hasSelectedServerLicenses() {
        return this.selectedServerLicenses.length > 0;
    }


    get detailsTabClass() { return this.activeTab === 'details' ? 'tab-pill active' : 'tab-pill'; }
    get contactsTabClass() { return this.activeTab === 'contacts' ? 'tab-pill active' : 'tab-pill'; }
    get serversTabClass() { return this.activeTab === 'servers' ? 'tab-pill active' : 'tab-pill'; }
    get licensesTabClass() { return this.activeTab === 'licenses' ? 'tab-pill active' : 'tab-pill'; }
    get devicesTabClass() { return this.activeTab === 'devices' ? 'tab-pill active' : 'tab-pill'; }
    get casesTabClass() { return this.activeTab === 'cases' ? 'tab-pill active' : 'tab-pill'; }

    get hasContacts() { return this.contacts && this.contacts.length > 0; }
    get hasServers() { return this.servers && this.servers.length > 0; }
    get hasLicenses() { return this.licenses && this.licenses.length > 0; }
    get hasDevices() { return this.devices && this.devices.length > 0; }
    get hasCases() { return this.cases && this.cases.length > 0; }

    handleCreateCase() {
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Create_Case__c'
            },
            state: {
                c__customerId: this.recordId
            }
        });
    }

    handleEdit() {
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Add_Customer__c'
            },
            state: {
                recordId: this.recordId,
                c__source: 'Customer_Detail__c'
            }
        });
    }

    handleOpenContactModal() {
        this.contactName = '';
        this.contactEmail = '';
        this.contactRole = '';
        this.contactPhone = '';
        this.modalErrors = {};
        this.isContactModalOpen = true;
    }

    handleCloseContactModal() {
        this.isContactModalOpen = false;
        this.modalErrors = {};
    }

    handleContactNameChange(event) { this.contactName = event.target.value; }
    handleContactEmailChange(event) { this.contactEmail = event.target.value; }
    handleContactRoleChange(event) { this.contactRole = event.target.value; }
    handleContactPhoneChange(event) { this.contactPhone = event.target.value; }

    handleCreateContactSubmit() {
        this.modalErrors = {};

        if (!this.contactName) {
            this.modalErrors.name = 'Name is required';
        }
        if (!this.contactEmail) {
            this.modalErrors.email = 'Email is required';
        } else if (!this.contactEmail.includes('@') || !this.contactEmail.includes('.')) {
            this.modalErrors.email = 'Enter a valid email address';
        }
        if (!this.contactRole) {
            this.modalErrors.role = 'Designation is required';
        }
        if (!this.contactPhone) {
            this.modalErrors.phone = 'Mobile is required';
        }

        if (Object.keys(this.modalErrors).length > 0) {
            return;
        }

        this.isLoading = true;
        createContact({
            accountId: this.recordId,
            name: this.contactName,
            email: this.contactEmail,
            role: this.contactRole,
            phone: this.contactPhone
        })
        .then(() => {
            this.successMessage = 'Contact created successfully';
            this.errorMessage = '';
            this.clearMessagesAfterDelay();
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Success',
                    message: 'Contact created successfully',
                    variant: 'success'
                })
            );
            this.isContactModalOpen = false;
            this.loadCustomerDetail();
        })
        .catch(error => {
            console.error('Error creating contact:', error);
            this.errorMessage = 'Error creating contact: ' + (error.body ? error.body.message : error.message);
            this.successMessage = '';
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error creating contact',
                    message: error.body ? error.body.message : error.message,
                    variant: 'error'
                })
            );
        })
        .finally(() => {
            this.isLoading = false;
        });
    }

    handleOpenServerModal() {
        this.serverName = '';
        this.serverMachineCode = '';
        this.serverDescription = '';
        this.serverOS = '';
        this.serverEnv = '';
        this.serverModalErrors = {};
        this.isServerModalOpen = true;
    }

    handleCloseServerModal() {
        this.isServerModalOpen = false;
        this.serverModalErrors = {};
    }

    handleServerCardClick(event) {
        const serverId = event.currentTarget.dataset.id;
        const match = this.servers.find(s => s.id === serverId);
        if (match) {
            this.selectedServer = match;
            this.isServerDetailModalOpen = true;
        }
    }

    handleCloseServerDetailModal() {
        this.isServerDetailModalOpen = false;
        this.selectedServer = {};
    }

    handleServerNameChange(event) { this.serverName = event.target.value; }
    handleServerMachineCodeChange(event) { this.serverMachineCode = event.target.value; }
    handleServerDescriptionChange(event) { this.serverDescription = event.target.value; }
    handleServerOSChange(event) { this.serverOS = event.target.value; }
    handleServerEnvChange(event) { this.serverEnv = event.target.value; }
    handleServerStatusChange(event) { this.isServerActive = event.target.checked; }

    async handleCreateServerSubmit() {
        this.serverModalErrors = {};

        if (!this.serverName) {
            this.serverModalErrors.name = 'Server Name is required';
        }
        if (!this.serverMachineCode) {
            this.serverModalErrors.machineCode = 'Machine Code is required';
        }

        if (Object.keys(this.serverModalErrors).length > 0) {
            this.serverModalErrors = { ...this.serverModalErrors };
            return;
        }

        // Use isServerSaving (not isLoading) so the modal stays visible during the API call
        this.isServerSaving = true;
        try {
            const isValid = await validateServerMachineCode({ machineCode: this.serverMachineCode });
            if (isValid) {
                await createServer({
                    accountId: this.recordId,
                    name: this.serverName,
                    machineCode: this.serverMachineCode,
                    description: this.serverDescription,
                    isActive: this.isServerActive,
                    operatingSystem: this.serverOS,
                    serverEnvironment: this.serverEnv
                });
                // Toast for internal Salesforce users (no-op in Experience Cloud)
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Success',
                        message: 'Server added successfully',
                        variant: 'success'
                    })
                );
                this.isServerModalOpen = false;
                this.isServerSaving = false;
                // Pass the message to loadCustomerDetail so it shows AFTER the reload (not before)
                this.loadCustomerDetail('Server added successfully');
            } else {
                this.serverModalErrors = {
                    machineCode: 'Invalid Machine Code in LMS.'
                };
                this.isServerSaving = false;
            }
        } catch (error) {
            console.error('Error creating/validating server:', error);
            const errMsg = error.body ? error.body.message : error.message;
            this.serverModalErrors = {
                machineCode: errMsg || 'Error validating machine code in LMS.'
            };
            this.errorMessage = 'Error adding server: ' + (errMsg || 'Error validating machine code in LMS.');
            this.successMessage = '';
            this.isServerSaving = false;
        }
    }

    handleOpenDeviceModal() {
        this.selectedDeviceId = '';
        this.deviceModalErrors = {};
        this.isDeviceModalOpen = true;
        if (this.wiredUnassignedDevicesResult) {
            refreshApex(this.wiredUnassignedDevicesResult);
        }
    }

    handleCloseDeviceModal() {
        this.isDeviceModalOpen = false;
        this.deviceModalErrors = {};
    }

    handleDeviceChange(event) {
        this.selectedDeviceId = event.detail.value;
    }

    handleAssignDeviceSubmit() {
        this.deviceModalErrors = {};

        if (!this.selectedDeviceId) {
            this.deviceModalErrors.deviceId = 'Please select a device';
        }

        if (Object.keys(this.deviceModalErrors).length > 0) {
            return;
        }

        this.isLoading = true;
        assignDevices({
            accountId: this.recordId,
            deviceIds: [this.selectedDeviceId]
        })
        .then(() => {
            this.successMessage = 'Device assigned successfully';
            this.errorMessage = '';
            this.clearMessagesAfterDelay();
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Success',
                    message: 'Device assigned successfully',
                    variant: 'success'
                })
            );
            this.isDeviceModalOpen = false;
            if (this.wiredUnassignedDevicesResult) {
                refreshApex(this.wiredUnassignedDevicesResult);
            }
            this.loadCustomerDetail();
        })
        .catch(error => {
            console.error('Error assigning device:', error);
            this.errorMessage = 'Error assigning device: ' + (error.body ? error.body.message : error.message);
            this.successMessage = '';
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error assigning device',
                    message: error.body ? error.body.message : error.message,
                    variant: 'error'
                })
            );
        })
        .finally(() => {
            this.isLoading = false;
        });
    }

    handleCloseErrorBanner() {
        this.errorMessage = '';
    }

    handleCloseSuccessBanner() {
        this.successMessage = '';
    }

    clearMessagesAfterDelay() {
        // eslint-disable-next-line @lwc/lwc/no-async-operation
        setTimeout(() => {
            this.successMessage = '';
        }, 5000);
    }

    handleDownloadLicense(event) {
        try {
            const licenseId = event.currentTarget.dataset.id;
            if (!this.licenses) {
                console.error('Licenses array is not loaded.');
                return;
            }
            const lic = this.licenses.find(l => l.id === licenseId);
            if (lic) {
                const licenseName = lic.name || '';
                const licenseKey = lic.licenseKey || '';
                const fileContent = `Name: ${licenseName}\nLicense Key: ${licenseKey}`;
                
                const element = document.createElement('a');
                element.href = 'data:text/plain;charset=utf-8,' + encodeURIComponent(fileContent);
                element.download = `${licenseName}_License.txt`;
                element.style.display = 'none';
                element.click();
            } else {
                console.error('License not found with ID:', licenseId);
            }
        } catch (error) {
            console.error('Error downloading license:', error);
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error downloading license',
                    message: error.message || error,
                    variant: 'error'
                })
            );
        }
    }
}