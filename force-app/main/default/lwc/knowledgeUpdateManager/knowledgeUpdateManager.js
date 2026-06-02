import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import saveUpdate from '@salesforce/apex/CMSUpdateController.saveUpdate';
import deleteUpdate from '@salesforce/apex/CMSUpdateController.deleteUpdate';
import reorderUpdates from '@salesforce/apex/CMSUpdateController.reorderUpdates';

export default class KnowledgeUpdateManager extends LightningElement {
    @api updates = [];

    @track isModalOpen = false;
    @track isSaving = false;
    @track modalData = {};
    @track isEditMode = false;
    @track dragStartIndex = null;

    get hasUpdates() {
        return this.updates && this.updates.length > 0;
    }

    get orderedUpdates() {
        const today = new Date().toISOString().split('T')[0];
        
        return [...this.updates]
            .sort((a, b) => (a.Sequence__c || 0) - (b.Sequence__c || 0))
            .map(upd => {
                let formattedExpiry = 'Indefinite';
                let expiryClass = 'expiry-text';
                
                if (upd.Expiry_Date__c) {
                    formattedExpiry = new Date(upd.Expiry_Date__c).toLocaleDateString('en-US', {
                        year: 'numeric',
                        month: 'short',
                        day: 'numeric'
                    });
                    
                    if (upd.Expiry_Date__c < today) {
                        formattedExpiry += ' (Expired)';
                        expiryClass = 'expiry-text expired';
                    }
                }

                return {
                    ...upd,
                    formattedExpiry,
                    expiryClass,
                    rowClass: upd.Active__c ? 'update-row active-row' : 'update-row inactive-row'
                };
            });
    }

    get typeOptions() {
        return [
            { label: 'General Announcement', value: 'General' },
            { label: 'Software Release', value: 'Software' },
            { label: 'Firmware Update', value: 'Firmware' },
            { label: 'Security Advisory', value: 'Security' }
        ];
    }

    get modalTitle() {
        return this.isEditMode ? 'Edit Announcement Banner' : 'Create New Announcement Banner';
    }

    // Drag and Drop
    handleDragStart(event) {
        this.dragStartIndex = event.currentTarget.dataset.index;
        event.currentTarget.classList.add('dragging');
        event.dataTransfer.effectAllowed = 'move';
        event.dataTransfer.setData('text/plain', event.currentTarget.dataset.id);
    }

    handleDragEnd(event) {
        event.currentTarget.classList.remove('dragging');
    }

    handleDragOver(event) {
        event.preventDefault();
        event.dataTransfer.dropEffect = 'move';
    }

    handleDrop(event) {
        event.preventDefault();
        const draggedId = event.dataTransfer.getData('text/plain');
        const dropRow = event.target.closest('.update-row');
        if (!dropRow) return;

        const dropIndex = dropRow.dataset.index;
        if (this.dragStartIndex === null || this.dragStartIndex === dropIndex) return;

        let list = [...this.orderedUpdates];
        const draggedItem = list.splice(this.dragStartIndex, 1)[0];
        list.splice(dropIndex, 0, draggedItem);

        const orderedIds = list.map(item => item.Id);

        reorderUpdates({ orderedIds })
            .then(() => {
                this.showToast('Success', 'Announcement sequence updated', 'success');
                this.dispatchEvent(new CustomEvent('refresh'));
            })
            .catch(error => {
                this.showToast('Error', 'Failed to update order: ' + error.body.message, 'error');
            });
    }

    // Toggle Active Status
    handleActiveToggle(event) {
        const updateId = event.target.dataset.id;
        const isActive = event.target.checked;
        const originalUpdate = this.updates.find(u => u.Id === updateId);

        if (originalUpdate) {
            const updatedUpdate = { ...originalUpdate, Active__c: isActive };
            saveUpdate({ upd: updatedUpdate })
                .then(() => {
                    this.showToast('Success', 'Announcement status updated', 'success');
                    this.dispatchEvent(new CustomEvent('refresh'));
                })
                .catch(error => {
                    this.showToast('Error', 'Failed to update status: ' + error.body.message, 'error');
                    event.target.checked = !isActive;
                });
        }
    }

    // Modal Action
    handleNewUpdate() {
        this.isEditMode = false;
        this.modalData = {
            Title__c: '',
            Update_Type__c: 'General',
            Expiry_Date__c: '',
            Link__c: '',
            Description__c: '',
            Active__c: true,
            Sequence__c: this.updates.length + 1
        };
        this.isModalOpen = true;
    }

    handleEditUpdate(event) {
        this.isEditMode = true;
        const updateId = event.target.dataset.id;
        const originalUpdate = this.updates.find(u => u.Id === updateId);
        if (originalUpdate) {
            this.modalData = { ...originalUpdate };
            this.isModalOpen = true;
        }
    }

    handleDeleteUpdate(event) {
        const updateId = event.target.dataset.id;
        const originalUpdate = this.updates.find(u => u.Id === updateId);

        if (confirm(`Are you sure you want to delete update banner "${originalUpdate.Title__c}"?`)) {
            deleteUpdate({ updateId })
                .then(() => {
                    this.showToast('Success', 'Announcement deleted successfully', 'success');
                    this.dispatchEvent(new CustomEvent('refresh'));
                })
                .catch(error => {
                    this.showToast('Error', 'Failed to delete announcement: ' + error.body.message, 'error');
                });
        }
    }

    handleInputChange(event) {
        const field = event.target.dataset.field;
        this.modalData = { ...this.modalData, [field]: event.target.value };
    }

    closeModal() {
        this.isModalOpen = false;
    }

    handleSave() {
        const allValid = [
            ...this.template.querySelectorAll('lightning-input'),
            ...this.template.querySelectorAll('lightning-textarea'),
            ...this.template.querySelectorAll('lightning-combobox')
        ].reduce((validSoFar, inputCmp) => {
            inputCmp.reportValidity();
            return validSoFar && inputCmp.checkValidity();
        }, true);

        if (!allValid) {
            this.showToast('Warning', 'Please fill in all required fields.', 'warning');
            return;
        }

        this.isSaving = true;
        
        const toSave = { ...this.modalData };
        delete toSave.formattedExpiry;
        delete toSave.expiryClass;
        delete toSave.rowClass;
        delete toSave.CreatedDate;

        saveUpdate({ upd: toSave })
            .then(() => {
                this.showToast('Success', 'Announcement banner saved successfully', 'success');
                this.isModalOpen = false;
                this.isSaving = false;
                this.dispatchEvent(new CustomEvent('refresh'));
            })
            .catch(error => {
                this.showToast('Error', 'Failed to save announcement: ' + error.body.message, 'error');
                this.isSaving = false;
            });
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}
